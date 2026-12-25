class_name SiegeScreen
extends Control
## The siege (the scr === 'siege' and 'placement' views of
## DeadPerimeter.jsx): the battlefield, the HD light pass, the HUD and
## the control bar that sat under the React canvas, now inside the view.
##
## Simulation: Siege.step() in fixed 1000/60 ms steps on gs.simNow, two
## per tick at 2x, none while paused; rendering reads the state at any
## frame rate. When the wave is over (gs.phase leaves "siege") the
## screen emits `ended(phase)` once; the caller saves and routes.
##
## Placement mode (mode = "barricade" / "turret"): the static fort with
## a ghost of the new emplacement under the cursor; a click in the green
## strip builds it (costs as the React buildBarricade / buildTurret),
## Esc or right click cancels. Emits `placement_done(built)`.

signal ended(phase: String)
signal placement_done(built: bool)

## The lessons of a first run (main.gd).
var drill: Drill

const BAR_H := 30.0

var gs: Dictionary
var mode: String = "siege"
var paused: bool = false
## Stops the clock without the pause overlay (screenshots, tests).
var frozen: bool = false
var _acc: float = 0.0
var _steps: int = 0
var _redraw := Redraw.new()
var _speed_fast: bool = false
var _ended: bool = false
var _back: SiegeBack
var _world: SiegeWorld
var _view: WorldView
var _post: ColorRect
var _hud: HudLayer
var _bar: HBoxContainer
var _chips: HBoxContainer
var _pause_btn: Button
var _speed_btn: Button
var _smoke_btn: Button
## The orders over the bar's left end, and what they showed last.
var _orders: HBoxContainer
var _order_btns: Dictionary = {}
var _orders_shown: Array = []
var _place: Dictionary = {}
var _shake: Vector2 = Vector2.ZERO
var _hold := {left = false, right = false}
var _last_frame_ms: float = 0.0
## Frame-time stats for the perf check (tools/web-smoke.mjs reads them).
var frame_ms: PackedFloat32Array = PackedFloat32Array()
## Script time per frame (simulation + drawing commands), ms, smoothed.
var script_ms: float = 0.0
var _draw_us: int = 0


func _init(state: Dictionary, place_kind: String = "") -> void:
	gs = state
	if place_kind != "":
		mode = "placement"
		_start_placement(place_kind)


func _ready() -> void:
	add_to_group("pad")
	name = "Siege"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	_view = WorldView.new()
	add_child(_view)
	_post = _view.post
	_back = SiegeBack.new()
	_back.screen = self
	_view.layers.add_child(_back)
	_world = SiegeWorld.new()
	_world.screen = self
	_view.layers.add_child(_world)
	Gfx.settle()
	Decals.reset()
	_post.visible = Gfx.screen_pass() and not WebHooks.test_option("nofx")
	_hud = HudLayer.new()
	_hud.screen = self
	add_child(_hud)
	if mode == "siege":
		_build_bar()
		if drill != null:
			add_child(drill)
	grab_focus()


# ── Control bar (the buttons under the React canvas) ───────────────

func _build_bar() -> void:
	_bar = HBoxContainer.new()
	_bar.name = "Bar"
	_bar.position = Vector2(4, World.CH - BAR_H + 2)
	_bar.size = Vector2(World.CW - 8, BAR_H - 4)
	_bar.add_theme_constant_override("separation", 4)
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_bar)
	_bar.add_child(_btn("Retreat", I18n.t("◀ RETREAT"), func() -> void: Siege.move_squad(gs, "retreat")))
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 3)
	_bar.add_child(_chips)
	_bar.add_child(_btn("Advance", I18n.t("ADVANCE ▶"), func() -> void: Siege.move_squad(gs, "advance")))
	_smoke_btn = _btn("Smoke", "", func() -> void: Siege.throw_smoke(gs))
	_smoke_btn.icon = Icons.texture("smoke", Vector2i(12, 12))
	_smoke_btn.tooltip_text = I18n.t("Smoke: gunmen and spitters lose sight of the squad")
	_bar.add_child(_smoke_btn)
	_pause_btn = _btn("Pause", I18n.t("⏸ PAUSE"), toggle_pause)
	_bar.add_child(_pause_btn)
	_speed_btn = _btn("Speed", "▶ 1×", func() -> void: Siege.toggle_speed(gs))
	_bar.add_child(_speed_btn)
	_bar.add_child(_btn("ZoomOut", "🔍−", func() -> void: Siege.set_zoom(gs, Siege.zoom_of(gs) / 1.25)))
	_bar.add_child(_btn("ZoomIn", "🔍+", func() -> void: Siege.set_zoom(gs, Siege.zoom_of(gs) * 1.25)))
	_rebuild_chips()
	_orders = HBoxContainer.new()
	_orders.name = "Orders"
	_orders.position = Vector2(4, World.CH - BAR_H - 27)
	_orders.add_theme_constant_override("separation", 3)
	add_child(_orders)
	for o: Array in [["Hold", "🛡 H", I18n.t("Hold: stay put, fire only at close range, +30% damage")], ["Focus", "🎯 T", I18n.t("Focus fire: everybody shoots the same enemy (or click on it)")],
			["Wall", "🏰 B", I18n.t("To the wall: with a breach open one man goes to close it, otherwise the squad runs back under it")], ["Ability", "⭐ E", I18n.t("Ability of the selected soldier, or of whoever can use one now")]]:
		var b := _btn(o[0], o[1], _order.bind(o[0]))
		b.tooltip_text = o[2]
		b.custom_minimum_size = Vector2(36, 23)
		_orders.add_child(b)
		_order_btns[o[0]] = b


func _order(id: String) -> void:
	if paused or gs.get("phase") != "siege":
		return
	match id:
		"Hold": SquadOrders.hold(gs)
		"Focus": SquadOrders.next_focus(gs)
		"Wall": SquadOrders.to_wall(gs)
		"Ability": Roles.use(gs, _able())


## Whose ability the key would use; with nobody ready, the next to be.
func _able() -> Dictionary:
	var s := Roles.siege_pick(gs)
	if not s.is_empty():
		return s
	var at := float(gs.get("simNow", 0.0))
	for o: Dictionary in gs["soldiers"]:
		if o["state"] != "dead" and not o.get("onExpedition", false) and not DRoles.of(o).is_empty() and (s.is_empty() or Roles.left(o, at) < Roles.left(s, at)):
			s = o
	return s


## [icon, ready, seconds left or ""] of the ability button.
func _ability_state() -> Array:
	var s := _able()
	var d := DRoles.of(s)
	if d.is_empty():
		return ["⭐", false, ""]
	var at := float(gs.get("simNow", 0.0))
	return [d["icon"], Roles.can(s, at) and Roles.useful(gs, s), Roles.wait_text(s, at)]


func _show_orders() -> void:
	var ab := _ability_state()
	var now := [SquadOrders.holding(gs), gs.get("focusId") != null, ab, Pad.active, not Threats.list(gs).is_empty()]
	if now == _orders_shown:
		return
	_orders_shown = now
	var lit := func(id: String, on: bool) -> void:
		(_order_btns[id] as Button).add_theme_color_override("font_color", C.wrn if on else C.txt)
		(_order_btns[id] as Button).self_modulate = Color(1.5, 1.7, 1.3) if on else Color.WHITE
	lit.call("Hold", now[0])
	lit.call("Focus", now[1])
	lit.call("Wall", now[4])
	for q: Array in [["Hold", "H"], ["Focus", "T"], ["Wall", "B"]]:
		(_order_btns[q[0]] as Button).text = Pad.label(q[1])
	var b: Button = _order_btns["Ability"]
	b.icon = Icons.texture(Icons.split(ab[0])[0], Vector2i(12, 12))
	b.text = ab[2] if ab[2] != "" else Pad.label("E")
	b.modulate = Color.WHITE if ab[1] else Color(1, 1, 1, 0.5)


func _btn(id: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = id
	var parts := Icons.split(text)
	if parts[0] != "":
		b.icon = Icons.texture(parts[0], Vector2i(12, 12))
		b.text = parts[1]
	else:
		b.text = text
	Style.mbtn(b)
	b.add_theme_font_size_override("font_size", 9)
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(0, BAR_H - 6)
	b.pressed.connect(cb)
	return b


func _rebuild_chips() -> void:
	for c in _chips.get_children():
		c.queue_free()
	var n := maxi(1, _alive_count())
	var w := clampf((World.CW - 440.0) / n - 3.0, 44.0, 92.0)
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false):
			continue
		var chip := SquadChip.new()
		chip.custom_minimum_size = Vector2(w, BAR_H - 6)
		chip.screen = self
		chip.sid = s["id"]
		_chips.add_child(chip)


## The bar in the view, or none when TouchPad has the buttons.
func show_bar(on: bool) -> void:
	if _bar != null:
		_bar.visible = on
		_orders.visible = on


## PhoneHud has the band of the view (a phone held upright).
var hud_out: bool = false


func hud_outside(on: bool) -> void:
	hud_out = on


## The same controls for a touch screen (TouchPad), panning included.
func touch_buttons() -> Array:
	if mode == "placement":
		return [{id = "PanLeft", text = "←", hold = func(d: bool) -> void: _hold["left"] = d},
			{id = "PanRight", text = "→", hold = func(d: bool) -> void: _hold["right"] = d},
			{id = "Build", side = 1, text = I18n.t("BUILD HERE"), on = true, press = _confirm_placement},
			{id = "Cancel", side = 1, text = I18n.t("DONE") if _place.get("laid", false) else I18n.t("CANCEL"), press = _cancel_placement}]
	var fast := int(gs.get("speed", 1)) > 1
	var out := [
		{id = "Retreat", text = "◀", sub = I18n.t("◀ RETREAT").trim_prefix("◀ "), press = Siege.move_squad.bind(gs, "retreat")},
		{id = "Advance", text = "▶", sub = I18n.t("ADVANCE ▶").trim_suffix(" ▶"), press = Siege.move_squad.bind(gs, "advance")},
		{id = "PanLeft", text = "←", hold = func(d: bool) -> void: _hold["left"] = d},
		{id = "PanRight", text = "→", hold = func(d: bool) -> void: _hold["right"] = d},
		{id = "Smoke", text = "💨 %d" % int(gs["resources"].get("smoke", 0)), on = Siege.smoke_left(gs) > 0.0, press = func() -> void: Siege.throw_smoke(gs)},
		{id = "ZoomOut", text = "🔍−", press = func() -> void: Siege.set_zoom(gs, Siege.zoom_of(gs) / 1.25)},
		{id = "ZoomIn", text = "🔍+", press = func() -> void: Siege.set_zoom(gs, Siege.zoom_of(gs) * 1.25)},
		{id = "Pause", text = "▶" if paused else "⏸", sub = I18n.t("▶ RESUME" if paused else "⏸ PAUSE").get_slice(" ", 1), on = paused, press = toggle_pause},
		{id = "Speed", text = "▶▶ 2×" if fast else "▶ 1×", on = fast, press = Siege.toggle_speed.bind(gs)},
	]
	var ab := _ability_state()
	out.append_array([
		{id = "Hold", text = "🛡", sub = I18n.t("HOLD"), on = SquadOrders.holding(gs), press = _order.bind("Hold")},
		{id = "Focus", text = "🎯", sub = I18n.t("FOCUS"), on = gs.get("focusId") != null, press = _order.bind("Focus")},
		{id = "Wall", text = "🏰", sub = I18n.t("TO THE WALL"), on = not Threats.list(gs).is_empty(), press = _order.bind("Wall")},
		{id = "Ability", text = ab[0], sub = ab[2] if ab[2] != "" else I18n.t("ABILITY"), on = ab[1], press = _order.bind("Ability")},
	])
	if hud_out:
		# The band's own button went with it.
		out.append({id = "Mute", text = "🔊" if Settings.sound else "🔇", on = not Settings.sound, press = func() -> void: Settings.set_sound(not Settings.sound)})
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false):
			continue
		var dry := int(s["ammo"]) == 0
		var b := {id = "Sol_%d" % int(s["id"]), side = 1, text = str(s["name"]), col = C.dng if dry else C.acc, on = gs.get("selectedSoldierId") == s["id"],
			sub = "%s %d/%d" % ["▲" if s.get("onRoof", false) else I18n.t("FMB").substr(int(s["lane"]), 1), int(s["ammo"]), int(s["maxAmmo"])],
			bar = float(s["hp"]) / maxf(1.0, float(s.get("maxHp", 100)))}
		if not s.get("onRoof", false):
			b["press"] = Siege.select_id.bind(gs, s["id"])
		out.append(b)
	return out


func toggle_pause() -> void:
	paused = not paused
	Audio.pause(paused)
	if _pause_btn != null:
		_pause_btn.text = I18n.t("▶ RESUME") if paused else Icons.split(I18n.t("⏸ PAUSE"))[1]
		_pause_btn.icon = null if paused else Icons.texture("pause", Vector2i(12, 12))


# ── Loop ───────────────────────────────────────────────────────────

## A held picture still answers to orders.
func _input(_event: InputEvent) -> void:
	_redraw.nudge()


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_steps = 0
	if mode == "siege" and not _ended:
		_tick(delta)
	elif mode == "placement":
		_pan_placement(minf(delta * 1000.0, 50.0))
		var target := clampf(float(_place["mouseWorldX"]) - World.CW / 2.0, 0.0, World.WORLD_W - World.CW)
		_place["cameraX"] = float(_place.get("cameraX", target)) + (target - float(_place.get("cameraX", target))) * 0.18
	if _redraw.due(_steps > 0 or mode == "placement", mode == "placement" or not (paused or frozen or _ended), [size, SpriteCache.screen_scale(), Gfx.level, _post.visible, Settings.sound, Pad.active, I18n.lang,
			gs.get("cameraX"), Siege.zoom_of(gs), gs.get("selectedSoldierId"), gs.get("squadTarget"), gs.get("squadLane"), hud_out, gs.get("focusId"), SquadOrders.holding(gs)], gs.get("radioMsg"), delta):
		_back.queue_redraw()
		_world.queue_redraw()
		_hud.queue_redraw()
		_view.refresh()
		var now := view_now()
		var scene := Lighting.siege_lights(_light_state(), now)
		Lighting.apply(_view.material_on(), Lighting.zoom_lights(scene, Siege.zoom_of(gs) if mode == "siege" else 1.0), now)
	var fast := int(gs.get("speed", 1)) > 1
	if _orders != null and _orders.visible:
		_show_orders()
	if _smoke_btn != null:
		var left := Siege.smoke_left(gs)
		var cans := int(gs["resources"].get("smoke", 0))
		var label := "%d" % cans if left <= 0.0 else "%d · %ds" % [cans, ceili(left / 1000.0)]
		if _smoke_btn.text != label:
			_smoke_btn.text = label
			_smoke_btn.disabled = cans <= 0 or left > 0.0
	if _speed_btn != null and fast != _speed_fast:
		_speed_fast = fast
		_speed_btn.text = "▶▶ 2×" if fast else "▶ 1×"
		_speed_btn.add_theme_color_override("font_color", C.wrn if fast else C.txt)
	var ms := Time.get_ticks_msec()
	if _last_frame_ms > 0:
		frame_ms.append(ms - _last_frame_ms)
		_adapt(ms - _last_frame_ms)
		if frame_ms.size() > 600:
			frame_ms = frame_ms.slice(frame_ms.size() - 600)
	_last_frame_ms = ms
	var used := Time.get_ticks_usec() - t0 + _draw_us
	script_ms = lerpf(script_ms, used / 1000.0, 0.05)
	Prewarm.run(maxi(2, 8 - (Time.get_ticks_usec() - t0) / 1000))


## The light pass off for the session (kept for the screens that ask it
## directly; the level itself is Gfx.level).
static var hd_off: bool:
	get:
		return not Gfx.screen_pass()
	set(v):
		if v:
			Gfx.level = Gfx.LOW


func _adapt(dt_ms: float) -> void:
	if Gfx.adapt(dt_ms):
		_post.visible = Gfx.screen_pass()


## The music this screen asks for (main.gd feeds Audio 4 times a
## second): siegeHeat of music.js, or the command theme while placing.
func ambience() -> Dictionary:
	var out := {night = 1.0, fire = 0.5} if mode == "siege" else {night = 0.8}
	if Weather.of_siege(gs, mode) == "rain":
		out["rain"] = 0.9
	return out


func music() -> Array:
	if mode != "siege":
		return ["command", 0.0, {}]
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var live := 0
	var near := 0
	for e: Dictionary in pool:
		if e["state"] != "dead":
			live += 1
			if float(e["x"]) < World.WX + 760:
				near += 1
	var I := 0.0 if gs.get("waveComplete", false) else minf(1.0, live / 18.0) * 0.3 + minf(1.0, near / 6.0) * 0.45 + (0.25 if float(gs["shakeTimer"]) > 0 else 0.0)
	var boss: Variant = gs.get("boss")
	return ["siege", I, {boss = boss is Dictionary and boss["state"] != "dead", low = float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"])) < 0.3, paused = paused}]


func _light_state() -> Dictionary:
	if mode == "siege":
		return gs
	var s := gs.duplicate()
	s["cameraX"] = _place.get("cameraX", 0.0)
	s["bullets"] = []
	s["effects"] = []
	s["humans"] = []
	return s


## The clock the view draws with: the siege clock, or wall time when
## placing (the React placement view animated on frame time).
func view_now() -> float:
	return float(gs.get("simNow", Siege.CLOCK0)) if mode == "siege" else float(Time.get_ticks_msec())


func _tick(delta: float) -> void:
	var dt := minf(delta * 1000.0, 50.0)
	if drill != null and is_instance_valid(drill) and not paused and not frozen:
		drill.tick(dt)
	if not paused and not frozen:
		_acc += dt * float(gs.get("speed", 1))
		while _acc >= Siege.STEP and _steps < 8:
			_acc -= Siege.STEP
			_steps += 1
			if not Siege.step(gs):
				break
		if _steps == 8:
			_acc = 0.0
		Audio.listener_x = float(gs.get("cameraX", 0.0))
		Audio.listener_zoom = Siege.zoom_of(gs)
		Audio.play_all(gs["soundQ"])
		gs["soundQ"].clear()
	if _hold["left"] or _hold["right"]:
		var cx := float(gs.get("cameraX", 0.0)) + (0.55 * dt) * ((1.0 if _hold["right"] else 0.0) - (1.0 if _hold["left"] else 0.0))
		gs["cameraX"] = Siege.clamp_cam(gs, cx)
	_shake = Vector2((randf() - 0.5) * 5, (randf() - 0.5) * 3) if float(gs["shakeTimer"]) > 0 else Vector2.ZERO
	if gs["phase"] != "siege" and not _ended:
		_ended = true
		Audio.pause(false)
		ended.emit(gs["phase"])
		return
	if _chips != null and _chips.get_child_count() != _alive_count():
		_rebuild_chips()


func _alive_count() -> int:
	var n := 0
	for s: Dictionary in gs["soldiers"]:
		if s["state"] != "dead" and not s.get("onExpedition", false):
			n += 1
	return n


## World -> screen transform (camera, zoom, shake).
func view() -> Transform2D:
	if mode == "placement":
		return Transform2D(0.0, Vector2(-float(_place.get("cameraX", 0.0)), 0))
	return Transform2D(0.0, _shake) * Siege.view_xform(gs)


# ── Input ──────────────────────────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var p := mb.position
		if mode == "placement":
			accept_event()
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_cancel_placement()
			elif mb.button_index == MOUSE_BUTTON_LEFT and p.y >= 38:
				_place["mouseWorldX"] = p.x + float(_place.get("cameraX", 0.0))
				_confirm_placement()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			Siege.set_zoom(gs, Siege.zoom_of(gs) * (1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), p.x)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			click(p)
			accept_event()
	elif event is InputEventMouseMotion and mode == "placement":
		_place["mouseWorldX"] = (event as InputEventMouseMotion).position.x + float(_place.get("cameraX", 0.0))


## A click on the view in canvas coordinates (onClick).
func click(p: Vector2) -> void:
	if not hud_out and Hud.HUD_MUTE.has_point(p):
		Settings.set_sound(not Settings.sound)
		return
	if not hud_out and Hud.HUD_SPEED.has_point(p):
		Siege.toggle_speed(gs)
		return
	if Hud.HUD_RADAR.has_point(p):
		var wx := (p.x - Hud.HUD_RADAR.position.x) / Hud.HUD_RADAR.size.x * World.WORLD_W
		gs["cameraX"] = Siege.clamp_cam(gs, wx - World.CW / Siege.zoom_of(gs) / 2.0)
		return
	if p.y <= 38 or (p.y >= World.CH - BAR_H and _bar != null and _bar.visible):
		return
	var w := Siege.screen_to_world(gs, p - _shake)
	Siege.click_world(gs, w.x, w.y)


func pad_map() -> String:
	return "place" if mode == "placement" else "menu" if paused or gs.get("phase") != "siege" else "siege"


## The soldier before or after the selected one (gamepad).
func next_soldier(step: int) -> void:
	var g := Siege.ground_soldiers(gs)
	if g.is_empty():
		return
	var i := g.map(func(s: Dictionary) -> int: return s["id"]).find(gs.get("selectedSoldierId"))
	i = posmod(i + step, g.size()) if i >= 0 else 0 if step > 0 else g.size() - 1
	if gs.get("selectedSoldierId") != g[i]["id"]:
		Siege.select_index(gs, i)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null:
		return
	var code := Keys.code(k)
	var left := code == KEY_LEFT or code == KEY_A
	var right := code == KEY_RIGHT or code == KEY_D
	if not k.pressed:
		if left:
			_hold["left"] = false
		if right:
			_hold["right"] = false
		return
	if code == KEY_ESCAPE:
		# First: cancelling takes this screen out of the tree.
		get_viewport().set_input_as_handled()
		if mode == "placement":
			_cancel_placement()
		elif not k.echo:
			toggle_pause()
		return
	var digit := Keys.digit(k)
	if left:
		_hold["left"] = true
	elif right:
		_hold["right"] = true
	elif mode == "placement":
		if (code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE) and not k.echo:
			get_viewport().set_input_as_handled()
			_confirm_placement()
		return
	elif code == KEY_F:
		if not k.echo:
			Siege.toggle_speed(gs)
	elif code == KEY_G:
		if not k.echo:
			Siege.throw_smoke(gs)
	elif code == KEY_H or code == KEY_T or code == KEY_B or code == KEY_E:
		if not k.echo:
			_order({KEY_H: "Hold", KEY_T: "Focus", KEY_B: "Wall", KEY_E: "Ability"}[code])
	elif code == KEY_PLUS or code == KEY_EQUAL or code == KEY_KP_ADD:
		Siege.set_zoom(gs, Siege.zoom_of(gs) * 1.25)
	elif code == KEY_MINUS or code == KEY_UNDERSCORE or code == KEY_KP_SUBTRACT:
		Siege.set_zoom(gs, Siege.zoom_of(gs) / 1.25)
	elif digit >= 0:
		Siege.select_index(gs, digit)
	else:
		return
	get_viewport().set_input_as_handled()


## Keys held when the window loses the focus never report their release.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold["left"] = false
		_hold["right"] = false


# ── Placement (buildBarricade / buildTurret / confirmPlacement) ────

## Whether the stash and the caps allow building `kind` now.
static func can_build(state: Dictionary, kind: String) -> bool:
	if DTraps.TRAPS.has(kind):
		return Traps.can_lay(state, kind)
	var r: Dictionary = state["resources"]
	if kind == "barricade":
		return int(r["materials"]) >= 15 and (state["barricades"] as Array).size() < int(DDifficulty.BALANCE["maxBarricades"])
	return int(r["materials"]) >= DQuests.turret_materials(state) and int(r.get("turretAmmo", 0)) >= int(DDifficulty.BALANCE["turretCostAmmo"]) \
		and (state["turrets"] as Array).size() < int(DDifficulty.BALANCE["maxTurrets"])


func _start_placement(kind: String) -> void:
	if DTraps.TRAPS.has(kind):
		var tx := float(World.WX + 300)
		_place = {kind = kind, mouseWorldX = tx, validRange = Vector2(World.WX + 90, World.WORLD_W - 700), cost = DTraps.of(kind)["cost"], cameraX = clampf(tx - World.CW / 2.0, 0.0, World.WORLD_W - World.CW)}
		return
	var mx := float(World.WX + (240 if kind == "barricade" else 60))
	_place = {
		kind = kind, mouseWorldX = mx,
		validRange = Vector2(World.WX + 50, World.WORLD_W - 100) if kind == "barricade" else Vector2(World.WX - 40, World.WX + 600),
		cost = {materials = 15} if kind == "barricade" else {materials = DQuests.turret_materials(gs), turretAmmo = int(DDifficulty.BALANCE["turretCostAmmo"])},
		cameraX = clampf(mx - World.CW / 2.0, 0.0, World.WORLD_W - World.CW),
	}


## Arrows / A D (and the touch pad) move the ghost along the strip; the
## camera follows it as it follows the pointer.
func _pan_placement(dt: float) -> void:
	if _hold["left"] == _hold["right"]:
		return
	var vr: Vector2 = _place["validRange"]
	var x := clampf(float(_place["mouseWorldX"]), vr.x, vr.y)
	_place["mouseWorldX"] = clampf(x + 0.55 * dt * (1.0 if _hold["right"] else -1.0), vr.x, vr.y)


func placement() -> Dictionary:
	return _place


func _confirm_placement() -> void:
	var vr: Vector2 = _place["validRange"]
	var mx := float(_place["mouseWorldX"])
	if mx < vr.x or mx > vr.y:
		return
	var x := clampf(mx, vr.x, vr.y)
	if DTraps.TRAPS.has(_place["kind"]):
		# Several in a row: Esc or the button when done.
		if Traps.lay(gs, _place["kind"], x):
			_place["laid"] = true
			Audio.play({t = "thud"})
		if not Traps.can_lay(gs, _place["kind"]):
			placement_done.emit(true)
		return
	var r: Dictionary = gs["resources"]
	var cost: Dictionary = _place["cost"]
	r["materials"] = int(r["materials"]) - int(cost["materials"])
	if _place["kind"] == "barricade":
		gs["barricades"].append(Ent.mk_barricade(x))
	else:
		r["turretAmmo"] = int(r.get("turretAmmo", 0)) - int(cost["turretAmmo"])
		gs["turrets"].append(Ent.mk_turret((gs["turrets"] as Array).size(), x))
	placement_done.emit(true)


func _cancel_placement() -> void:
	placement_done.emit(bool(_place.get("laid", false)))


## The backdrop and the fort.
class SiegeBack:
	extends Control
	var screen: SiegeScreen

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		SiegeView.draw_back(self, screen.gs, screen.view_now(), screen.view(), screen.mode, screen.placement())
		screen._draw_us = Time.get_ticks_usec() - t0


## The world layer: actors, effects, conditions.
class SiegeWorld:
	extends Control
	var screen: SiegeScreen

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
		material = LivePaint.shader_material()

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		SiegeView.draw_world(self, screen.gs, screen.view_now(), screen.view(), screen.mode, screen.placement())
		screen._draw_us += Time.get_ticks_usec() - t0


## The HUD layer, over the light pass.
class HudLayer:
	extends Control
	var screen: SiegeScreen

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gs := screen.gs
		if screen.mode == "placement":
			Hud.d_placement(self, screen.placement())
			return
		Hud.d_hud(self, gs, screen.view_now(), not Settings.sound, not screen.hud_out)
		if screen._bar.visible:
			draw_rect(Rect2(0, World.CH - SiegeScreen.BAR_H, World.CW, SiegeScreen.BAR_H), Color(0.02, 0.033, 0.018, 0.93))
			draw_rect(Rect2(0, World.CH - SiegeScreen.BAR_H - 1, World.CW, 1), Color(0.45, 0.74, 0.25, 0.5))
		if screen.paused:
			Hud.d_pause(self)


## A squad member's chip in the control bar (select / state / ammo / HP).
class SquadChip:
	extends Control
	var screen: SiegeScreen
	var sid: int

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP

	var _shown: Array = []

	func _process(_d: float) -> void:
		var s := _sol()
		if s.is_empty():
			return
		var now := [screen.gs.get("selectedSoldierId") == sid, s["ammo"], s["maxAmmo"], s["hp"], s.get("maxHp"), s["lane"], s.get("onRoof"), s["state"], s["name"], size, I18n.lang, Siege.ground_soldiers(screen.gs).size(), s.get("role", ""), _ready_now(s), s.get("hold", false)]
		if now != _shown:
			_shown = now
			queue_redraw()

	func _ready_now(s: Dictionary) -> bool:
		return Roles.can(s, float(screen.gs.get("simNow", 0.0)))

	func _sol() -> Dictionary:
		for s: Dictionary in screen.gs["soldiers"]:
			if s["id"] == sid:
				return s
		return {}

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var s := _sol()
			if not s.is_empty() and not s.get("onRoof", false):
				Siege.select_id(screen.gs, sid)
			accept_event()

	func _draw() -> void:
		var s := _sol()
		if s.is_empty():
			return
		var gs := screen.gs
		var sel: bool = gs.get("selectedSoldierId") == sid
		var dry := int(s["ammo"]) == 0
		var hp := maxf(0.0, float(s["hp"]) / float(s.get("maxHp", 100)))
		var hc := HudKit.level_col(hp)
		HudKit.plate(self, Rect2(Vector2.ZERO, size), Color("#c8f4a0") if sel else HudKit.BAD if dry else HudKit.EDGE, 1.0, Color.TRANSPARENT, Color("#2c5a1c") if sel else Color("#101a0c"), 3)
		var hk := Siege.ground_soldiers(gs).map(func(x: Dictionary) -> int: return x["id"]).find(sid) + 1
		var wide := size.x >= 80
		var x := 4.0
		if hk > 0 and hk < 10:
			HudKit.text(self, x, 10.5, str(hk), 7, HudKit.WARN, true)
			x += 6
		var ammo_s := "%d/%d" % [int(s["ammo"]), int(s["maxAmmo"])]
		var ammo_w := HudKit.width(ammo_s, 7, true)
		var lane_s := "▲" if s.get("onRoof", false) else I18n.t("FMB").substr(int(s["lane"]), 1)
		var name_w: float = size.x - x - 3 - (ammo_w + 10 if wide else 0)
		# A full squad leaves 40-odd pixels a chip: the name shrinks to fit
		# and the rounds go next to the health bar.
		var nm := str(s["name"])
		HudKit.text(self, x, 10.5, HudKit.cut(nm, HudKit.fit(nm, 9, name_w, true, 5), name_w, true), HudKit.fit(nm, 9, name_w, true, 5), HudKit.BAD if dry else Color.WHITE if sel else Color("#b4ec80"), true)
		if wide:
			HudKit.text(self, size.x - 4 - ammo_w - 9, 10.5, lane_s, 7, HudKit.DIM, true)
			HudKit.text(self, size.x - 4, 10.5, ammo_s, 7, HudKit.BAD if dry else HudKit.TXT, true, 1)
		var st: String = "ROOF" if s.get("onRoof", false) else "MELEE" if s["state"] == "knife" else str(s["state"]).to_upper()
		var st_s := I18n.t(st) if wide else str(int(s["ammo"]))
		var st_w := HudKit.width(st_s, 7)
		var rd := DRoles.of(s)
		var bx := 4.0
		if not rd.is_empty():
			HudKit.icon(self, Icons.split(rd["icon"])[0], 3, 12.5, 9, 1.0 if _ready_now(s) else 0.35)
			bx = 14.0
		HudKit.bar(self, Rect2(bx, 15, size.x - 4 - bx - (st_w + 4), 4), hp, hc)
		HudKit.text(self, size.x - 4, 20, st_s, 7, HudKit.BAD if dry and not wide else HudKit.TXT, false, 1)

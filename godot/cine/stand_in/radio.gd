class_name CineRadio
## STAND-IN for the cinematics until the siege stage lands its port:
##   src/audio/radio.js     pushRadio (the evac and defeat callouts)
##   src/render/hud.js      dRadioSubtitle (the radio panel)
##   src/render/portrait.js dPortrait (speaker portrait with static)
## Same names and inputs in snake_case, except that the clock is passed
## in (`now`, ms) instead of read from performance.now().

const RADIO_CPS := 15.0
const PANEL_W := 470.0
const PANEL_H := 60.0
## Head-and-shoulders crop of the rig (feet at the origin).
const CROP := Rect2(-12.5, -66.5, 29, 29)

const RADIO_LINES := {
	evacIn = ["Black Hawk inbound", "Bird on approach", "Eyes on the LZ"],
	evacBoard = ["Door's open!", "Move move move!", "Get them aboard!", "Last call, civvies!"],
	evacOut = ["Wheels up!", "Going home!", "RTB confirmed", "Omega, we have them"],
	defeat = ["I'm out!", "They're everywhere!", "For Fort Omega!", "Cover me!",
		"Mag dry!", "Tell my family...", "Hold the line!", "No more rounds!"],
}

## Named voices (radio.js SPEAKERS) the cinematics use.
const SPEAKERS := {
	command = {name = "Central Command", color = "#ff9a70", pitch = "low"},
}

const PITCHES := ["low", "mid", "high"]


## pushRadio(state, category, opts): picks a line, stores it on
## state.radioMsg for the panel and speaks it.
static func push_radio(state: Dictionary, category: String, opts: Dictionary, now: float) -> void:
	var cd: float = opts.get("cooldown", 1300.0)
	if state.has("_lastRadioAt") and now - float(state["_lastRadioAt"]) < cd:
		return
	state["_lastRadioAt"] = now
	var pool: Array = RADIO_LINES.get(category, [])
	if pool.is_empty():
		return
	var text: String = opts.get("line", pool[randi() % pool.size()])
	var npc: Dictionary = SPEAKERS.get(opts.get("from", ""), {})
	var pitch: Variant
	if opts.has("pitch"):
		pitch = opts["pitch"]
	elif not npc.is_empty():
		pitch = npc["pitch"]
	else:
		var h := 0
		for i in text.length():
			h = (h * 31 + text.unicode_at(i)) & 0xFFFFFFFF
		if h >= 0x80000000:
			h -= 0x100000000
		pitch = PITCHES[absi(h) % PITCHES.size()]
	var name: Variant = npc.get("name") if not npc.is_empty() else null
	var who: Dictionary = {npc = opts["from"]} if not npc.is_empty() else {}
	state["radioMsg"] = {
		line = text, params = opts.get("params", {}), name = name, who = who, npc = not npc.is_empty(),
		at = now, dur = opts.get("dur", 2200.0), category = category, urgent = opts.get("urgent", false),
	}
	var voice := who.duplicate()
	voice["pitch"] = pitch
	voice["urgent"] = opts.get("urgent", false)
	if not Cine.rehearsing:
		Audio.speak(text, opts.get("params", {}), voice)


static func _speaker(m: Dictionary) -> Dictionary:
	var who: Dictionary = m.get("who", {})
	var npc: Dictionary = SPEAKERS.get(who.get("npc", ""), {})
	if not npc.is_empty():
		return {name = I18n.t(npc["name"]), col = Color(npc["color"])}
	var nm: Variant = m.get("name")
	return {name = nm if nm != null else I18n.t("Radio"), col = Color("#8aff8a") if who.has("soldier") else Color("#9ad0ff")}


static func _wrap(ctx: Canvas2D, text: String, max_w: float) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for w in text.split(" "):
		var try_line := "%s %s" % [cur, w] if cur != "" else w
		if ctx.measure_text(try_line) > max_w and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = try_line
	if cur != "":
		out.append(cur)
	return out


## The radio panel for any state with a radioMsg (dRadioSubtitle).
static func d_radio_subtitle(ctx: Canvas2D, state: Dictionary, now: float, top: Variant = null) -> void:
	var rm: Dictionary = state.get("radioMsg", {})
	if rm.is_empty():
		return
	var age := now - float(rm["at"])
	var text := I18n.t(rm["line"], rm.get("params", {}))
	var type_ms := text.length() / RADIO_CPS * 1000.0
	var hold := maxf(float(rm["dur"]), type_ms + 1600.0)
	if age < 0.0 or age >= hold:
		return
	var alpha := clampf(age / 120.0 if age < 120.0 else 1.0 - maxf(0.0, (age - (hold - 360.0)) / 360.0), 0.0, 1.0)
	if alpha <= 0.0:
		return
	var sp := _speaker(rm)
	var col: Color = sp["col"]
	var w := PANEL_W
	ctx.save()
	ctx.font = "bold 12px monospace"
	var lines := _wrap(ctx, text, w - 82.0).slice(0, 3)
	var h := maxf(PANEL_H, 30.0 + lines.size() * 15.0)
	var x := (World.CW - w) / 2.0
	var y: float = top if top != null else World.CH - 40.0 - h
	ctx.global_alpha = alpha
	ctx.fill_style = Canvas2D.rgba(6, 10, 6, 0.86)
	ctx.fill_rect(x, y, w, h)
	ctx.stroke_style = Canvas2D.rgba(120, 180, 100, 0.55)
	ctx.line_width = 1.0
	ctx.stroke_rect(x + 0.5, y + 0.5, w - 1.0, h - 1.0)
	ctx.fill_style = Color(col, 0.8)
	ctx.fill_rect(x, y, 3.0, h)
	d_portrait(ctx, rm.get("who", {}), x + 8.0, y + (h - 52.0) / 2.0, 52.0, age, 1.0, now)
	ctx.stroke_style = Canvas2D.rgba(120, 180, 100, 0.4)
	ctx.stroke_rect(x + 7.5, y + (h - 52.0) / 2.0 - 0.5, 53.0, 53.0)
	# Name + transmit light
	var typing := age < type_ms
	ctx.font = "bold 10px monospace"
	ctx.text_align = "left"
	ctx.fill_style = col
	ctx.fill_text("◉ " + str(sp["name"]).to_upper(), x + 70.0, y + 14.0)
	ctx.text_align = "right"
	ctx.font = "8px monospace"
	ctx.fill_style = Color("#ff6a4a") if typing and int(age / 300.0) % 2 == 0 else Canvas2D.rgba(184, 204, 170, 0.45)
	ctx.fill_text(I18n.t("● TX") if typing else I18n.t("○ RX"), x + w - 8.0, y + 13.0)
	# Typewriter text, tinted by what kind of call it is.
	var cat: String = rm.get("category", "")
	var tint := Color("#ffaa66") if cat in ["hurt", "lowAmmo", "baseHit"] else Color("#ffd66a") if cat == "retreat" \
		else Color("#ff8888") if cat == "defeat" else Color("#d8ecd0")
	ctx.text_align = "left"
	ctx.font = "bold 12px monospace"
	ctx.fill_style = tint
	var left := int(age / 1000.0 * RADIO_CPS)
	for i in lines.size():
		if left <= 0:
			break
		var ln: String = lines[i]
		var shown := ln.substr(0, left)
		ctx.fill_text(shown, x + 70.0, y + 31.0 + i * 15.0)
		if typing and left <= ln.length():
			ctx.fill_rect(x + 71.0 + ctx.measure_text(shown), y + 22.0 + i * 15.0, 6.0, 11.0)
		left -= ln.length() + 1
	ctx.restore()


# ── Portraits (portrait.js) ────────────────────────────────────────

static func _headset() -> Callable:
	return func(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			g.stroke_style = Color("#1a1a1c")
			g.line_width = 1.3
			g.begin_path()
			g.arc(-1.0, -0.5, R + 1.2, -PI * 0.95, -PI * 0.35)
			g.stroke()
			g.fill_style = Color("#26282a")
			g.begin_path()
			g.ellipse(-1.5, 0.5, 2.4, 3.1, 0.0, 0.0, TAU)
			g.fill()
			g.stroke_style = Color("#2e3032")
			g.line_width = 0.9
			g.begin_path()
			g.move_to(-0.5, 2.0)
			g.quad_to(R * 0.4, 5.5, R * 0.9, 4.4)
			g.stroke()
			g.fill_style = Color("#111111")
			g.begin_path()
			g.arc(R * 0.92, 4.3, 0.9, 0.0, TAU)
			g.fill())


static func _both(a: Callable, b: Callable) -> Callable:
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, ang: float) -> void:
		a.call(T, G, hx, hy, R, ang)
		b.call(T, G, hx, hy, R, ang)


static func _look_for(who: Dictionary) -> Array:
	if who.has("soldier"):
		var s: Dictionary = who["soldier"]
		var extra := {}
		if s.get("jacket") != null:
			extra["jacket"] = Color(s["jacket"]) if s["jacket"] is String else s["jacket"]
		return ["s|%s|%s" % [s.get("name", ""), CineActors.look_seed(s)], func() -> Dictionary:
			return CineActors.human_look(CineActors.actor_kind(s), CineActors.look_seed(s), extra)]
	if who.get("npc", "") == "command":
		return ["n|command", func() -> Dictionary:
			var l := CineActors.human_look("police", 3)
			l.merge({skin = Color("#d6a283"), hair = Color("#9a968c"), beard = null, shirt = Color("#24304a"), sleeve = Color("#24304a"), patch = Color("#d8c070"),
				headgear = _both(Humanoid.cap(Color("#1a2236"), Color("#0a0a0a"), true), _headset())}, true)
			return l]
	return ["n|unknown", func() -> Dictionary:
		var l := Humanoid.human_look("recruit", 7)
		l.merge({mask = null, eyewear = null, headgear = _both(Humanoid.helmet(Color("#3a4628")), _headset())}, true)
		return l]


static func _portrait_frame(who: Dictionary, size: float) -> SpriteCache.Frame:
	var lf := _look_for(who)
	var box := Rect2(0, 0, size, size)
	return SpriteCache.frame("portrait|%s|%d" % [lf[0], int(size)], box, func(T: VecCanvas) -> void:
		T.fill_style = T.radial_gradient(size * 0.55, size * 0.35, size * 0.1, size * 0.5, size * 0.5, size * 0.75) \
			.add_stop(0.0, Color("#1c2c18")).add_stop(1.0, Color("#060a06"))
		T.fill_rect(0, 0, size, size)
		var k := size / CROP.size.x
		T.save()
		T.scale(k, k)
		T.translate(-CROP.position.x, -CROP.position.y)
		var look: Dictionary = (lf[1] as Callable).call()
		var G := Humanoid.rig(Humanoid.stand_pose(0.0, {lean = 0.03, head = -0.03}))
		Humanoid.paint_arm(T, G, Humanoid.fk_arm(G, -0.12, 0.2), look, true)
		Humanoid.paint_torso(T, G, look)
		Humanoid.paint_head(T, G, look)
		Humanoid.paint_arm(T, G, Humanoid.fk_arm(G, 0.08, 0.25), look, false)
		T.restore(), 1.0)


## A portrait with live static: scanlines, snow and a horizontal tear
## for the first moments of a transmission (dPortrait).
static func d_portrait(ctx: Canvas2D, who: Dictionary, x: float, y: float, size: float, age: float, alpha: float, now: float) -> void:
	var f := _portrait_frame(who, size)
	ctx.save()
	ctx.global_alpha = alpha
	var tear := age < 260.0
	# Phosphor wash (a multiply by a pale green) as the draw colour.
	var wash := Color("#d6e8cc")
	ctx.save()
	ctx.translate(x + ((randf() - 0.5) * 4.0 if tear else 0.0), y)
	ctx.draw_texture(f.tex, Rect2(0, 0, size, size), wash)
	ctx.restore()
	if tear:
		var ty := randf() * size
		var th := 3.0 + randf() * 6.0
		ctx.save()
		ctx.translate(x + (randf() - 0.5) * 10.0, y)
		ctx.draw_texture_region(f.tex, Rect2(0, ty, size, th), Rect2(0, ty * f.k, size * f.k, th * f.k), wash)
		ctx.restore()
	# Scanlines
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.22)
	var sy := y
	while sy < y + size:
		ctx.fill_rect(x, sy, size, 1.0)
		sy += 2.0
	# Snow: a few specks, heavier while the channel opens.
	var n := 60 if tear else 14
	for i in n:
		var v := int(randf() * 200.0 + 55.0)
		ctx.fill_style = Canvas2D.rgba(v, v, v, 0.18 + randf() * 0.3)
		ctx.fill_rect(x + randf() * size, y + randf() * size, 1.0, 1.0)
	# Rolling bright band
	var by := y + fmod(now / 18.0, size + 10.0) - 10.0
	ctx.fill_style = Canvas2D.rgba(180, 230, 160, 0.06)
	ctx.fill_rect(x, maxf(by, y), size, minf(6.0, y + size - maxf(by, y)))
	ctx.restore()

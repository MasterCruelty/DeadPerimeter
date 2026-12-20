class_name CommandStub
extends Control
## A minimal command center between waves, standing in for the real
## management screen (stage 3): the day and wave, the stash, the next
## wave's intel and condition, and the buttons that matter to the siege
## (DEPLOY, build a barricade or a turret). It also prewarms the next
## wave's sprite frames while the player reads.
##
## Hand-off to the real command center: it only needs Game.state (the
## React `gs`) and the signals below; main.gd does the rest
## (Siege.start_wave, the siege screen, saving, transmissions, defeat).

signal deploy_requested
signal build_requested(kind: String)
signal title_requested

var _box: VBoxContainer


func _ready() -> void:
	name = "Command"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#030504")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cc)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel_box())
	cc.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_box.custom_minimum_size = Vector2(460, 0)
	panel.add_child(_box)
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())
	Prewarm.queue_siege(Game.state)


func music() -> Array:
	return ["command", 0.0, {}]


func _process(_d: float) -> void:
	Prewarm.run(6.0)


func build() -> void:
	for c in _box.get_children():
		c.queue_free()
	var gs := Game.state
	_box.add_child(Style.label(I18n.t("DAY {d} · WAVE {w}/{max}", {d = gs["day"], w = gs["wave"], max = DDifficulty.BALANCE["maxWaves"]}), 16, C.acc, true))
	var r: Dictionary = gs["resources"]
	_box.add_child(Style.label("%s %d/%d   %s %d   %s %d   %s %d   %s %d" % [I18n.t("WALL"), roundi(float(gs["baseHp"])), roundi(float(gs["baseMaxHp"])),
		I18n.t("AMMO"), int(r["ammo"]), I18n.t("FOOD"), int(r["food"]), I18n.t("materials").to_upper(), int(r["materials"]), I18n.t("medicine").to_upper(), int(r["medicine"])], 11, C.txt))
	var mod: Variant = Siege.ensure_next_wave_mod(gs)
	var intel := Siege.wave_intel(gs["wave"], mod)
	var parts := []
	for p: Array in intel["parts"]:
		if int(p[0]) > 0:
			parts.append("%d %s" % [p[0], I18n.t(p[1])])
	_box.add_child(Style.label(", ".join(parts), 11, Color("#cc5544") if intel["human"] else C.txt))
	if intel["boss"] != "":
		_box.add_child(Style.label(I18n.t("☠ BOSS: {name}", {name = I18n.t(intel["boss"])}), 11, Color("#ff5533"), true))
	if mod is String:
		var md: Dictionary = DWaveMods.WAVE_MODS[mod]
		_box.add_child(Style.label("%s %s" % [md["icon"], I18n.t(md["name"])], 11, Color(md["color"]), true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	var dep := Button.new()
	dep.name = "Deploy"
	dep.text = I18n.t("⚔ DEPLOY")
	Style.btn(dep)
	dep.pressed.connect(func() -> void: deploy_requested.emit())
	row.add_child(dep)
	for kind: String in ["barricade", "turret"]:
		var b := Button.new()
		b.name = "Build" + kind.capitalize()
		var label := I18n.t("🪵 BARRICADE") if kind == "barricade" else I18n.t("🛠 MG TURRET")
		var parts := Icons.split(label)
		b.icon = Icons.texture(parts[0], Vector2i(12, 12)) if parts[0] != "" else null
		b.text = parts[1]
		Style.mbtn(b)
		b.disabled = not SiegeScreen.can_build(gs, kind)
		b.pressed.connect(func() -> void: build_requested.emit(kind))
		row.add_child(b)
	var back := Button.new()
	back.name = "Title"
	back.text = I18n.t("BACK")
	Style.mbtn(back)
	back.pressed.connect(func() -> void: title_requested.emit())
	row.add_child(back)

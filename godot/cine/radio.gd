class_name CineRadio
## Radio calls inside a cinematic: Radio.push_radio and the siege's radio
## panel (Hud.d_radio_subtitle) on the cinematic's own clock, which tests
## and captures drive by hand.


## Radio.push_radio(state, category, opts), silent while a coming moment
## is rehearsed.
static func push_radio(state: Dictionary, category: String, opts: Dictionary, now: float) -> void:
	if Cine.rehearsing:
		return
	var was := Radio.fixed_now
	Radio.fixed_now = now
	Radio.push_radio(state, category, opts)
	Radio.fixed_now = was


static func panel(st: CineStage, state: Dictionary, now: float, top: float = -1.0) -> void:
	if st.dry:
		st.top(func(_ci: CanvasItem, _v: Transform2D) -> void: Portrait.frame(null, 52))
		return
	if state.get("radioMsg") is Dictionary:
		st.top(func(ci: CanvasItem, _v: Transform2D) -> void:
			var was := Radio.fixed_now
			Radio.fixed_now = now
			Hud.d_radio_subtitle(ci, state, top)
			Radio.fixed_now = was)

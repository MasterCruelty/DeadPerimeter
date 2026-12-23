class_name Css
## CSS colour strings of the React tables and painters ("#rgb",
## "#rrggbb", "rgba(r,g,b,a)", "rgb()", "hsl(h,s%,l%)") as Colors.

static var _cache: Dictionary[String, Color] = {}


static func c(s: Variant) -> Color:
	if s is Color:
		return s
	var key := str(s)
	if _cache.has(key):
		return _cache[key]
	var col := Color.WHITE
	var t := key.strip_edges()
	if t.begins_with("#"):
		col = Color(t)
	elif t.begins_with("rgb"):
		var inner := t.substr(t.find("(") + 1).trim_suffix(")")
		var p := inner.split(",")
		col = Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)
	elif t.begins_with("hsl"):
		var inner := t.substr(t.find("(") + 1).trim_suffix(")")
		var p := inner.split(",")
		col = _hsl(float(p[0]), float(p[1].trim_suffix("%")) / 100.0, float(p[2].trim_suffix("%")) / 100.0)
	_cache[key] = col
	return col


static func a(s: Variant, alpha: float) -> Color:
	var col := c(s)
	col.a *= alpha
	return col


static func _hsl(h: float, s: float, l: float) -> Color:
	var k := func(n: float) -> float: return fmod(n + h / 30.0, 12.0)
	var A := s * minf(l, 1.0 - l)
	var f := func(n: float) -> float:
		var kk: float = k.call(n)
		return l - A * maxf(-1.0, minf(minf(kk - 3.0, 9.0 - kk), 1.0))
	return Color(f.call(0.0), f.call(8.0), f.call(4.0))

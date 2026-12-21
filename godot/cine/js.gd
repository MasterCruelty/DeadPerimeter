class_name Js
## JavaScript semantics the ported cinematic code leans on: reading a
## key that may be missing (undefined), `a ?? b`, `a || b` on values,
## slices with negative indices, `{...a, k: v}`.


## o.k — null when o has no such key (JS undefined).
static func g(o: Variant, k: String) -> Variant:
	if o is Dictionary:
		return (o as Dictionary).get(k)
	if o is Object:
		return (o as Object).get(k)
	return null


## a ?? b
static func nz(a: Variant, b: Variant) -> Variant:
	return a if a != null else b


## JS truthiness.
static func truthy(a: Variant) -> bool:
	match typeof(a):
		TYPE_NIL: return false
		TYPE_BOOL: return a
		TYPE_INT: return a != 0
		TYPE_FLOAT: return a != 0.0 and not is_nan(a)
		TYPE_STRING, TYPE_STRING_NAME: return a != ""
	return true


## a || b on values.
static func or_(a: Variant, b: Variant) -> Variant:
	return a if truthy(a) else b


static func ix(v: Variant) -> int:
	return int(v)


## Array or string slice, negative indices from the end.
static func slice(x: Variant, a: float = 0.0, b: Variant = null) -> Variant:
	var n: int = len(x)
	var i := int(a)
	if i < 0:
		i = maxi(0, n + i)
	var j: int = n if b == null else int(b)
	if j < 0:
		j = maxi(0, n + j)
	i = mini(i, n)
	j = clampi(j, i, n)
	if x is String:
		return (x as String).substr(i, j - i)
	return (x as Array).slice(i, j)


## {...a, ...b}
static func merge(a: Variant, b: Dictionary) -> Dictionary:
	var d: Dictionary = (a as Dictionary).duplicate() if a is Dictionary else {}
	d.merge(b, true)
	return d


static func find(arr: Array, fn: Callable) -> Variant:
	for v: Variant in arr:
		if truthy(fn.call(v)):
			return v
	return null


## Object.entries: [[key, value], ...] in insertion order.
static func entries(d: Dictionary) -> Array:
	var out: Array = []
	for k: Variant in d:
		out.append([k, d[k]])
	return out


static func reversed(arr: Array) -> Array:
	var r := arr.duplicate()
	r.reverse()
	return r


## o[k]: dictionaries by key, arrays and strings by index; null when
## missing (JS undefined).
static func at(o: Variant, k: Variant) -> Variant:
	if o is Dictionary:
		return (o as Dictionary).get(k)
	if o is Array or o is String or o is PackedStringArray:
		var i := int(k)
		return o[i] if i >= 0 and i < len(o) else null
	return null


## typeof as JS names it.
static func type_of(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL: return "undefined"
		TYPE_BOOL: return "boolean"
		TYPE_INT, TYPE_FLOAT: return "number"
		TYPE_STRING, TYPE_STRING_NAME: return "string"
		TYPE_CALLABLE: return "function"
	return "object"


## Math.round: halves go up (-2.5 -> -2), unlike roundf.
static func rnd(v: float) -> float:
	return floorf(v + 0.5)

class_name WebStore
## Keeps what the player must not lose when the page closes at once.
##
## In the browser user:// is a file system in memory. The engine copies
## it to IndexedDB after a later frame, and that takes its time: a page
## closed within half a second of a change lost it, and a hidden tab
## draws no frames at all. localStorage is written before the call
## returns, so each such file has a copy there: keep() after every write,
## drop() when the file is deleted, restore() before the first read.
## Every write goes to both, so the copy is never the older one.
## Outside the browser all of this does nothing.

const PREFIX := "dp-godot:"
## The copy of a deleted file; any other copy starts with FILE.
const GONE := "0"
const FILE := "1"

## Tests stand in for localStorage with this (key -> value).
static var fake: Variant = null


static func _on() -> bool:
	return fake is Dictionary or OS.has_feature("web")


static func _write(path: String, value: String) -> void:
	if fake is Dictionary:
		(fake as Dictionary)[PREFIX + path] = value
		return
	# No room or no permission: no copy at all rather than an old one.
	JavaScriptBridge.eval("(function(k,v){try{localStorage.setItem(k,v)}catch(e){try{localStorage.removeItem(k)}catch(f){}}})(%s,%s)" % [JSON.stringify(PREFIX + path), JSON.stringify(value)], true)


static func _read(path: String) -> Variant:
	if fake is Dictionary:
		return (fake as Dictionary).get(PREFIX + path)
	return JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)}catch(e){return null}})()" % JSON.stringify(PREFIX + path), true)


## The file at `path` has just been written.
static func keep(path: String) -> void:
	if _on():
		_write(path, FILE + FileAccess.get_file_as_string(path))


## The file at `path` has just been deleted.
static func drop(path: String) -> void:
	if _on():
		_write(path, GONE)


## Brings the file at `path` up to its copy, before it is read.
static func restore(path: String) -> void:
	if not _on():
		return
	var v: Variant = _read(path)
	if not (v is String) or v == "":
		return
	var there := FileAccess.file_exists(path)
	if v == GONE:
		if there:
			DirAccess.remove_absolute(path)
		return
	var text := (v as String).substr(1)
	if there and FileAccess.get_file_as_string(path) == text:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()

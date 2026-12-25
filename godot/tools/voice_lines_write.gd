extends RefCounted
## The half of voice_lines.gd that needs the autoloads.


func run(path: String) -> void:
	var out: Array[Dictionary] = []
	var seen := {}
	for l: Dictionary in I18n.langs:
		I18n.lang = l["id"]
		I18n._dict = I18n._dicts.get(l["id"], {})
		for e in VoiceList.all():
			var text := Speech.text(e["line"], e["params"], l["speech"])
			var key := "%s|%s|%s" % [l["speech"], e["voice"], text]
			if text == "":
				push_error("no %s for: %s" % [l["id"], e["line"]])
			elif seen.get(key, e["mood"]) != e["mood"]:
				push_error("two ways of saying: %s (%s, %s)" % [key, seen[key], e["mood"]])
			elif not seen.has(key):
				seen[key] = e["mood"]
				out.append({lang = l["speech"], voice = e["voice"], text = text, gap = e["gap"], mood = e["mood"]})
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(out, " "))
	print("%d lines" % out.size())

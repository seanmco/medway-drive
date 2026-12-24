extends SceneTree
## Text saved in the wrong encoding shows as rubbish on screen (the sat nav arrows of 2.0.1 did). Looks for it in every
## script, scene and data file that holds words.   godot --headless --path . --script res://tools/encoding_test.gd

func _initialize() -> void:
	var bad := 0
	var seen := 0
	var marks: Array[String] = []
	# the first letters UTF-8 turns into when it is read as Windows-1252
	for pair in [[0xE2, 0x2020], [0xE2, 0x20AC], [0xE2, 0x201A], [0xE2, 0x2013], [0xE2, 0x153], [0xC2, 0xA3], [0xC2, 0xB7], [0xC2, 0xB0], [0xC3, 0xA9], [0xC3, 0x2014]]:
		marks.append(String.chr(pair[0]) + String.chr(pair[1]))
	for dir in ["res://scripts", "res://scenes", "res://data/missions", "res://data/story"]:
		for f in _files(dir):
			seen += 1
			var n := 0
			for line in FileAccess.get_file_as_string(f).split("\n"):
				n += 1
				for m in marks:
					if line.contains(m):
						bad += 1
						print("TEST encoding FAIL ", f, ":", n, "  ", line.strip_edges().left(120))
						break
	if seen < 100:
		bad += 1
		print("TEST encoding FAIL only ", seen, " files read")
	print("TEST encoding %s (%d bad of %d files)" % ["PASS" if bad == 0 else "FAIL", bad, seen])
	quit(0 if bad == 0 else 1)

func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir + "/" + d))
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["gd", "tscn", "json"]:
			out.append(dir + "/" + f)
	return out

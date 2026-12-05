extends SceneTree
## Writes the license notices that go with every build:  godot --headless -s tools/notices.gd -- <file> [<file> ...]


func _initialize() -> void:
	var text: String = load("res://game/licenses.gd").text()
	for path: String in OS.get_cmdline_user_args():
		var f := FileAccess.open(path, FileAccess.WRITE)
		if not f:
			push_error("Cannot write " + path)
			quit(1)
			return
		f.store_string(text)
	quit()

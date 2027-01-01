extends Node
## Player settings, saved between sessions.

signal changed

const FILE := "user://settings.cfg"
var data := {name = "", gun = 1, side = -1, address = "", map = "any", level = 1, mouse = 1.0, volume = 0.8, fov = 75.0, quality = 1, fullscreen = true}


func _enter_tree() -> void:
	var f := ConfigFile.new()
	if f.load(FILE) == OK:
		for k in data:
			var v: Variant = f.get_value("player", k, data[k])
			if typeof(v) == typeof(data[k]):
				data[k] = v


func put(key: String, value: Variant) -> void:
	data[key] = value
	var f := ConfigFile.new()
	for k in data:
		f.set_value("player", k, data[k])
	f.save(FILE)
	changed.emit()

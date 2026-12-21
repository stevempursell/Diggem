extends SceneTree
## Headless check that the model importer put TurnPart on every Turn node:
##   godot --headless --path . -s tools/check_turn.gd


func _init() -> void:
	var d := DirAccess.open("res://assets/models")
	for f in d.get_files():
		if not f.ends_with(".glb"):
			continue
		var scene: Node = (load("res://assets/models/" + f) as PackedScene).instantiate()
		var out: Array = []
		_walk(scene, out)
		print(f, ": ", ", ".join(out) if not out.is_empty() else "(static)")
		scene.free()
	quit()


func _walk(n: Node, out: Array) -> void:
	var nm := String(n.name)
	if nm.begins_with("Turn"):
		out.append("%s[%s]" % [nm, "ok %.1f" % n.speed if n.get_script() != null else "NO SCRIPT"])
	elif nm.begins_with("Spin"):
		out.append(nm)
	for c in n.get_children():
		_walk(c, out)

@tool
extends EditorScenePostImport
## Runs when Godot imports a model from assets/models (set as the import script
## in each .glb.import). Gives every node named "Turn..." the TurnPart script:
## "TurnSlow..." parts drift round (dishes, beacons), the rest whirr (fans).

const TURN := preload("res://scripts/world/turn_part.gd")


func _post_import(scene: Node) -> Object:
	_visit(scene)
	return scene


func _visit(n: Node) -> void:
	var nm := String(n.name)
	if n is Node3D and nm.begins_with("Turn"):
		n.set_script(TURN)
		n.set("speed", 0.9 if nm.begins_with("TurnSlow") else 7.0)
	for c in n.get_children():
		_visit(c)

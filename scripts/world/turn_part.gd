extends Node3D
## A model part that always turns: a radar dish, a beacon, a cooling fan.
## The model importer (scripts/import/model_post_import.gd) puts this on every
## node whose name starts with "Turn", so the Blender models animate anywhere
## they are placed, with no game code. Parts named "Spin..." are different:
## MachineView turns those only while the machine is working.
## The part turns around its own forward axis (Blender's +Y when modelled).

@export var speed := 5.0  # radians per second


func _ready() -> void:
	# Start each part at its own angle so a row of machines doesn't move in step.
	rotate_object_local(Vector3.FORWARD, float(hash(get_path()) % 628) / 100.0)


func _process(delta: float) -> void:
	rotate_object_local(Vector3.FORWARD, speed * delta)

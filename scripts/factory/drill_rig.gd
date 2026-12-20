class_name DrillRig
extends Machine
## Bores into the face in front of it, a bite at a time, sloping slightly down.
## Ore goes out the back onto a conveyor. Waste rock is thrown onto a spoil heap
## beside the rig, so every hole makes a hill. When it has bored as far as its
## boom reaches, it stops: moving it to a new face is the player's job.

const BITE_RADIUS := 1.8
const BITE_INTERVAL := 0.75
const REACH := 18.0
const STEP := 0.5
const SLOPE := 0.35
const BUFFER_CAP := 30
const ROCK_PER_LUMP := 10

var buffer: Array[StringName] = []
var travelled := 0.0
var spoil_rock := 0
var head := Vector3.ZERO
var mined_total := 0
var _timer := 0.0
var _out_timer := 0.0
## Set by the factory each bite, for the view's sparks: position, normal, colour.
var last_bite: Array = []


func _init(d: MachineDef, f: Factory, c: Vector2i, rotation: int, y: float) -> void:
	super(d, f, c, rotation, y)
	head = center() + forward3() * 1.8 + Vector3(0, -0.4, 0)


func spoil_point() -> Vector3:
	var right := Vector3(-forward3().z, 0, forward3().x)
	return center() + right * 3.2 - forward3() * 0.5


func tick(dt: float) -> void:
	_out_timer -= dt
	if _out_timer <= 0.0 and not buffer.is_empty():
		_out_timer = 0.35
		if push(buffer[0], back_cell()):
			buffer.pop_front()
	if travelled >= REACH:
		spinning = false
		status = "Face worked out. Move the rig to a new face."
		return
	if buffer.size() >= BUFFER_CAP:
		spinning = false
		status = "Output full. Run a conveyor from the back."
		return
	spinning = true
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = BITE_INTERVAL
	var got := Digging.bite(factory.voxel_tool, head, BITE_RADIUS)
	var n := 0
	var best: StringName = &"rock"
	var best_n := 0
	for id in got:
		n += got[id]
		if id == &"rock":
			spoil_rock += got[id]
		else:
			for i in got[id]:
				buffer.append(id)
			if got[id] > best_n:
				best = id
				best_n = got[id]
	mined_total += n
	if n > 0:
		last_bite = [head, -forward3(), Db.item_color(best)]
	if n < 3:
		var step := forward3() * STEP + Vector3(0, -SLOPE * STEP, 0)
		head += step
		travelled += STEP
	while spoil_rock >= ROCK_PER_LUMP:
		spoil_rock -= ROCK_PER_LUMP
		factory.add_spoil(spoil_point())
	status = "Boring %d%%   ore waiting %d" % [int(travelled / REACH * 100), buffer.size()]


func interact() -> String:
	var took := 0
	while not buffer.is_empty() and GameState.pack_space() > 0:
		GameState.add_item(buffer.pop_front(), 1)
		took += 1
	return "Took %d ore from the rig" % took if took else "The rig has no ore waiting"


func describe() -> String:
	return "Drill rig\n%s\n[E] take waiting ore" % status


func held_items() -> Dictionary:
	var d := {}
	for id in buffer:
		_add(d, id, 1)
	return d

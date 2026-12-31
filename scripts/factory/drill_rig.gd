class_name DrillRig
extends Machine
## Bores into the face in front of it, a bite at a time, sloping slightly down.
## Ore goes out the back onto a conveyor. Waste rock is thrown onto a spoil heap
## beside the rig, so every hole makes a hill. When it has bored as far as its
## boom reaches, it stops: moving it to a new face is the player's job.

const BITE_RADIUS := 1.3
## Cubic metres of ground it cuts a minute at full power. One placement bores
## about 95 m3, so a rig works a face for roughly 20 minutes.
const RATE_M3_PER_MIN := 5.0
const REACH := 18.0
const STEP := 0.5
const SLOPE := 0.35
const BUFFER_CAP := 60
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
	if factory.power_ratio <= 0.01:
		spinning = false
		status = "No power. Build solar arrays or a generator."
		return
	spinning = true
	# _timer is the volume still to grind before the next bite.
	_timer -= dt * factory.power_ratio * RATE_M3_PER_MIN / 60.0
	if _timer > 0.0:
		return
	# A rig cuts with the same drill heads as the hand drill: the best one
	# the factory has paid for.
	var hard := Geology.hardness_at(head)
	if hard > GameState.hand_tool().hardness:
		spinning = false
		status = "Rock too hard (hardness %d). Order a better drill at the lander." % hard
		return
	var got := Digging.bite(factory.voxel_tool, head, BITE_RADIUS, self)
	if Digging.last_status == Digging.UNLOADED:
		# The rig keeps its own ground loaded (MachineView), but right after a
		# load it may not be ready yet. Wait rather than bore through what
		# would read as open air.
		spinning = false
		status = "Waiting for the ground to load"
		return
	if Digging.last_status == Digging.BLOCKED:
		spinning = false
		status = "Blocked: something is built in its path"
		return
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
	_timer += Digging.last_volume
	if n > 0:
		last_bite = [head, -forward3(), Db.item_color(best)]
	if Digging.last_volume < 3:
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


func save_state() -> Dictionary:
	return {
		"buffer": Array(buffer).map(func(s): return String(s)),
		"travelled": travelled,
		"spoil_rock": spoil_rock,
		"head": [head.x, head.y, head.z],
		"mined_total": mined_total,
	}


func load_state(d: Dictionary) -> void:
	buffer = id_list_from_json(d.get("buffer", []))
	travelled = d.get("travelled", 0.0)
	spoil_rock = int(d.get("spoil_rock", 0))
	var h: Array = d.get("head", [])
	if h.size() == 3:
		head = Vector3(h[0], h[1], h[2])
	mined_total = int(d.get("mined_total", 0))


const POWER_KW := 8.0


func power_draw() -> float:
	return POWER_KW if travelled < REACH and buffer.size() < BUFFER_CAP else 0.0

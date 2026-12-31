class_name Frames
extends Node3D
## Steel frames: a 3D grid of 2 m slots that bolt onto any rock face, the way
## a static grid does in Space Engineers. A frame may sink a little into the
## rock; once placed it stays put, even if the rock around it is dug away.
## A machine placed in a frame sits on the frame's floor, and belts in frames
## can turn to carry straight up or down, so a production line can climb a
## quarry wall from the ore at the bottom to the launch pad at the top.
##
## Slot s spans x s.x*2..+2, y s.y*2..+2, z s.z*2..+2.

## Ray layer used to aim at frames. Separate from the machine layer so the
## player can walk through the open lattice and stand on its floor plate.
const AIM_LAYER := 8

var factory: Factory
var slots: Dictionary = {}   # Vector3i -> Node3D

static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D


static func slot_of(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / Factory.CELL), floori(p.y / Factory.CELL), floori(p.z / Factory.CELL))


static func slot_origin(s: Vector3i) -> Vector3:
	return Vector3(s.x + 0.5, s.y, s.z + 0.5) * Factory.CELL


func has(s: Vector3i) -> bool:
	return slots.has(s)


## True when `m` is mounted in frames rather than standing on the ground.
func holds(m: Machine) -> bool:
	return slots.has(m.slot()) and is_equal_approx(m.base_y, m.level * Factory.CELL)


## Can a frame go in slot `s`? Returns {ok, reason}.
func can_place(s: Vector3i) -> Dictionary:
	if slots.has(s):
		return {"ok": false, "reason": "There's already a frame here"}
	if factory.map.has(s):
		return {"ok": false, "reason": "Something is already built here"}
	var o := slot_origin(s)
	var vt := factory.voxel_tool
	var mid := o + Vector3(0, 1, 0)
	if not vt.is_area_editable(AABB(o - Vector3(1.5, 0.5, 1.5), Vector3(3, 3, 3))):
		return {"ok": false, "reason": "Too far away"}
	# It may clip into the rock, but not be buried in it.
	if vt.get_voxel_f(Vector3i(mid.round())) < -0.6:
		return {"ok": false, "reason": "Buried in rock. Dig it out or pick a spot on the face"}
	for d in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		if slots.has(s + d):
			return {"ok": true, "reason": ""}
	# Touching rock: any corner or face centre (pushed a little outward) is solid.
	for x in [-1.15, 0.0, 1.15]:
		for y in [-0.15, 1.0, 2.15]:
			for z in [-1.15, 0.0, 1.15]:
				var p := o + Vector3(x, y, z)
				if vt.get_voxel_f(Vector3i(p.round())) < 0.0:
					return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "A frame has to touch rock or another frame"}


func place(s: Vector3i) -> void:
	var root := Node3D.new()
	root.position = slot_origin(s)
	var mi := MeshInstance3D.new()
	mi.mesh = frame_mesh()
	root.add_child(mi)
	# The floor plate is solid so the player can stand on a frame; the whole
	# box is on the aim layer so the build tool can point at the slot.
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Factory.MACHINE_LAYER
	floor_body.collision_mask = 0
	floor_body.set_meta("frame_slot", s)
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(2.0, 0.12, 2.0)
	fs.shape = fb
	fs.position.y = 0.06
	floor_body.add_child(fs)
	root.add_child(floor_body)
	var aim := StaticBody3D.new()
	aim.collision_layer = AIM_LAYER
	aim.collision_mask = 0
	aim.set_meta("frame_slot", s)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.96, 1.96, 1.96)
	cs.shape = box
	cs.position.y = 1.0
	aim.add_child(cs)
	root.add_child(aim)
	add_child(root)
	slots[s] = root


## Takes a frame down if nothing is mounted in it. Returns "" or why not.
func remove(s: Vector3i) -> String:
	if not slots.has(s):
		return "No frame there"
	if factory.map.has(s):
		return "Take the machine off the frame first"
	slots[s].queue_free()
	slots.erase(s)
	return ""


func save_state() -> Array:
	var out := []
	for s in slots:
		out.append([s.x, s.y, s.z])
	return out


func load_state(a) -> void:
	if a is Array:
		for v in a:
			place(Vector3i(int(v[0]), int(v[1]), int(v[2])))


## The lattice: four posts, top and bottom rails, a cross brace on each side
## and a grated floor plate. Built once and shared by every frame.
static func frame_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := 0.12
	for x in [-0.94, 0.94]:
		for z in [-0.94, 0.94]:
			_box(st, Vector3(x, 1.0, z), Vector3(t, 2.0, t))
	for y in [0.06, 1.94]:
		for x in [-0.94, 0.94]:
			_box(st, Vector3(x, y, 0), Vector3(t, t, 2.0))
		for z in [-0.94, 0.94]:
			_box(st, Vector3(0, y, z), Vector3(2.0, t, t))
	# Diagonal braces on two sides.
	for side in [-0.94, 0.94]:
		_beam(st, Vector3(side, 0.1, -0.9), Vector3(side, 1.9, 0.9), 0.08)
		_beam(st, Vector3(-0.9, 0.1, side), Vector3(0.9, 1.9, side), 0.08)
	_box(st, Vector3(0, 0.05, 0), Vector3(1.9, 0.06, 1.9))
	st.generate_normals()
	_mesh = st.commit()
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.42, 0.44, 0.46)
	_mat.metallic = 0.6
	_mat.roughness = 0.55
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.surface_set_material(0, _mat)
	return _mesh


static func _box(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	for f in faces:
		var a: Vector3 = c + corners[f[0]]
		var b: Vector3 = c + corners[f[1]]
		var d: Vector3 = c + corners[f[2]]
		var e: Vector3 = c + corners[f[3]]
		st.add_vertex(a); st.add_vertex(d); st.add_vertex(b)
		st.add_vertex(a); st.add_vertex(e); st.add_vertex(d)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, t: float) -> void:
	var axis := b - a
	var len := axis.length()
	var basis := Basis.looking_at(axis.normalized(), Vector3.UP if absf(axis.normalized().y) < 0.95 else Vector3.RIGHT)
	var h := Vector3(t, t, len) * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	var mid := (a + b) * 0.5
	for f in faces:
		var p := []
		for i in f:
			p.append(mid + basis * corners[i])
		st.add_vertex(p[0]); st.add_vertex(p[2]); st.add_vertex(p[1])
		st.add_vertex(p[0]); st.add_vertex(p[3]); st.add_vertex(p[2])

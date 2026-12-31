class_name Factory
extends Node3D
## The build grid and everything placed on it.
## Machines are simulation objects (Machine and subclasses) ticked at a fixed
## rate; each has a MachineView child node that only draws it.
##
## The grid is 2 m cells. On open ground a machine stands on the ground under
## it, so the ground has to be level first: that is what the Grader tool is
## for. Frames (frames.gd) add a full 3D grid of 2 m slots that bolt onto any
## rock face; a machine placed in a frame sits exactly on its layer, and belts
## there can turn to carry straight up or down, so a line can climb a quarry
## wall. Every machine lives in `map` under its 3D slot (x, layer, z).

const CELL := 2.0
const TICK := 0.05
const LEVEL_TOLERANCE := 0.75
const TERRAIN_MASK := 1
const MACHINE_LAYER := 2

var kinds := {
	&"conveyor": Conveyor,
	&"hopper": Hopper,
	&"smelter": Smelter,
	&"fabricator": Fabricator,
	&"drill": DrillRig,
	&"launch_pad": LaunchPad,
	&"solar": SolarArray,
	&"generator": LumenGenerator,
	&"burner": BurnerGenerator,
	&"battery": Battery,
	&"assembler": Assembler,
	&"splitter": Splitter,
	&"sorter": Sorter,
}

var terrain: VoxelTerrain
var voxel_tool: VoxelTool
var map: Dictionary = {}          # Vector3i slot -> Machine
var cols: Dictionary = {}         # Vector2i column -> Array of machines in it
var frames: Frames
var machines: Array[Machine] = []
var views: Dictionary = {}        # Machine -> MachineView
var _acc := 0.0
var clock: DayCycle

## The lander's own cell: enough to run a fabricator at a crawl, no more.
const LANDER_KW := 2.0
## Share of wanted power machines are getting this tick, 0..1.
var power_ratio := 1.0
var power_wanted := 0.0
var power_supplied := 0.0
var generator_load := 0.0
## Positive when batteries are charging, negative when they are carrying the grid.
var battery_flow := 0.0


## Where the lander stands; its footing is protected like a machine's.
var lander_pos := Vector3.INF
const LANDER_HALF := 2.6
## Depth of ground under a machine that digging may not touch.
const FOOTING_DEPTH := 3.0


func setup(t: VoxelTerrain) -> void:
	terrain = t
	voxel_tool = t.get_voxel_tool()
	voxel_tool.channel = VoxelBuffer.CHANNEL_SDF
	Digging.guard = undermines
	frames = Frames.new()
	frames.factory = self
	add_child(frames)


## True when a sphere would cut into the footing of a machine (other than
## `ignore`) or of the lander, which would leave it hanging in the air.
func undermines(center: Vector3, radius: float, ignore: Object = null) -> bool:
	var c_lo := cell_of(center - Vector3(radius, 0, radius))
	var c_hi := cell_of(center + Vector3(radius, 0, radius))
	for x in range(c_lo.x, c_hi.x + 1):
		for z in range(c_lo.y, c_hi.y + 1):
			for m: Machine in cols.get(Vector2i(x, z), []):
				# Machines on frames hang from the frame, not the ground.
				if m == ignore or frames.holds(m):
					continue
				var box_lo := Vector3(m.cell.x * CELL, m.base_y - FOOTING_DEPTH, m.cell.y * CELL)
				var box_hi := Vector3((m.cell.x + m.def.footprint.x) * CELL, m.base_y + 0.5, (m.cell.y + m.def.footprint.y) * CELL)
				if _sphere_hits_box(center, radius, box_lo, box_hi):
					return true
	if lander_pos != Vector3.INF:
		var lo := lander_pos + Vector3(-LANDER_HALF, -FOOTING_DEPTH, -LANDER_HALF)
		var hi := lander_pos + Vector3(LANDER_HALF, 0.5, LANDER_HALF)
		if _sphere_hits_box(center, radius, lo, hi):
			return true
	return false


static func _sphere_hits_box(c: Vector3, r: float, lo: Vector3, hi: Vector3) -> bool:
	var nearest := c.clamp(lo, hi)
	return nearest.distance_squared_to(c) < r * r


## The machine in slot `s`. Unless `exact`, a machine one layer up or down
## also counts, since graded ground next to each other can straddle a layer.
func machine_at(s: Vector3i, exact := false) -> Machine:
	var m: Machine = map.get(s)
	if m or exact:
		return m
	m = map.get(s + Vector3i(0, 1, 0))
	return m if m else map.get(s - Vector3i(0, 1, 0))


## A machine standing in column `c` (the lowest, or the one nearest `near_y`).
func machine_in(c: Vector2i, near_y := NAN) -> Machine:
	var best: Machine = null
	for m: Machine in cols.get(c, []):
		if best == null or (is_nan(near_y) and m.base_y < best.base_y) \
				or (not is_nan(near_y) and absf(m.base_y - near_y) < absf(best.base_y - near_y)):
			best = m
	return best


static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## The footprint's corner cell when the player aims at `p`.
static func origin_for(def: MachineDef, p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL - def.footprint.x * 0.5 + 0.5), floori(p.z / CELL - def.footprint.y * 0.5 + 0.5))


func ground_height(x: float, z: float, near_y: float) -> Variant:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 6.0, z), Vector3(x, near_y - 8.0, z), TERRAIN_MASK)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else null


## Checks whether `def` can go at `origin`. Returns {ok, y, reason}.
func check_placement(def: MachineDef, origin: Vector2i, near_y: float) -> Dictionary:
	if def.unlock_tier > GameState.tier:
		return {"ok": false, "y": near_y, "reason": "Unlocks at containment tier %d" % def.unlock_tier}
	if not GameState.is_unlocked(def):
		return {"ok": false, "y": near_y, "reason": "Needs its work order. Pay it at the lander with [U]"}
	var heights: Array[float] = []
	for x in def.footprint.x:
		for z in def.footprint.y:
			var c := origin + Vector2i(x, z)
			var there := machine_in(c, near_y)
			if there and absf(there.base_y - near_y) < 2.5:
				return {"ok": false, "y": near_y, "reason": "Something is already built here"}
			for o in [Vector2(0.25, 0.25), Vector2(1.75, 0.25), Vector2(0.25, 1.75), Vector2(1.75, 1.75), Vector2(1, 1)]:
				var h = ground_height(c.x * CELL + o.x, c.y * CELL + o.y, near_y)
				if h == null:
					return {"ok": false, "y": near_y, "reason": "No ground under it"}
				heights.append(h)
	var lo: float = heights.min()
	var hi: float = heights.max()
	if hi - lo > LEVEL_TOLERANCE:
		return {"ok": false, "y": hi, "reason": "Ground not level (%.1f m). Flatten it with the Grader [2]" % (hi - lo)}
	if not GameState.can_afford(def.cost):
		return {"ok": false, "y": hi, "reason": "Not enough materials"}
	return {"ok": true, "y": hi, "reason": ""}


## Checks whether `def` can be mounted in the frame at slot `s` (its whole
## footprint needs empty frames on that layer). Returns {ok, y, reason}.
func check_in_frame(def: MachineDef, s: Vector3i, dir: int) -> Dictionary:
	var y := s.y * CELL
	if def.unlock_tier > GameState.tier:
		return {"ok": false, "y": y, "reason": "Unlocks at containment tier %d" % def.unlock_tier}
	if not GameState.is_unlocked(def):
		return {"ok": false, "y": y, "reason": "Needs its work order. Pay it at the lander with [U]"}
	if def.kind == &"launch_pad":
		return {"ok": false, "y": y, "reason": "The launch pad has to stand on open ground"}
	for x in def.footprint.x:
		for z in def.footprint.y:
			var t := Vector3i(s.x + x, s.y, s.z + z)
			if not frames.has(t):
				return {"ok": false, "y": y, "reason": "Needs a frame under every part of it"}
			if map.has(t):
				return {"ok": false, "y": y, "reason": "Something is already built here"}
	if not GameState.can_afford(def.cost):
		return {"ok": false, "y": y, "reason": "Not enough materials"}
	return {"ok": true, "y": y, "reason": ""}


func place(def: MachineDef, origin: Vector2i, dir: int, y: float) -> Machine:
	var script: GDScript = kinds.get(def.kind)
	if script == null:
		push_error("Unknown machine kind %s" % def.kind)
		return null
	var m: Machine = script.new(def, self, origin, dir if def.footprint == Vector2i.ONE else 0, y)
	# Only belts turn to face up or down.
	if m.dir >= Machine.UP and def.kind != &"conveyor":
		m.dir = 0
	for s in m.slots():
		map[s] = m
	for c in m.cells():
		if not cols.has(c):
			cols[c] = []
		cols[c].append(m)
	machines.append(m)
	var view := MachineView.new()
	view.machine = m
	add_child(view)
	views[m] = view
	return m


## How many items taking `m` down would put in the pack.
func refund_count(m: Machine) -> int:
	var n := 0
	for id in m.def.cost:
		n += m.def.cost[id]
	var held := m.held_items()
	for id in held:
		n += held[id]
	return n


## Takes a machine down and gives back its cost and anything inside it.
## The caller checks first that it all fits (refund_count vs pack space).
func remove(m: Machine) -> void:
	for s in m.slots():
		map.erase(s)
	for c in m.cells():
		cols[c].erase(m)
		if cols[c].is_empty():
			cols.erase(c)
	machines.erase(m)
	var back := m.def.cost.duplicate()
	var held := m.held_items()
	for id in held:
		back[id] = back.get(id, 0) + held[id]
	for id in back:
		GameState.add_item(id, back[id])
	views[m].play_dismantle()
	views.erase(m)


## Drops a lump of waste rock on top of the spoil heap at `p`.
## The heap grows upward until it is a few metres tall, then spreads.
const SPOIL_MAX_HEIGHT := 6.0


func add_spoil(p: Vector3) -> void:
	var spread := 0.6
	for attempt in 4:
		var at := Vector3(p.x + randf_range(-spread, spread), p.y, p.z + randf_range(-spread, spread))
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 30, 0), at + Vector3(0, -8, 0), TERRAIN_MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var top: float = hit.position.y if hit else p.y
		if top - p.y < SPOIL_MAX_HEIGHT or attempt == 3:
			at.y = top + 0.2
			# Never pile onto a machine's cell.
			if cols.has(cell_of(at)):
				return
			Digging.add_lump(voxel_tool, at, 1.25)
			return
		spread += 1.2


func _physics_process(delta: float) -> void:
	_acc += delta
	while _acc >= TICK:
		_acc -= TICK
		_balance_power()
		for m in machines:
			m.tick(TICK)


## Shares the site grid out. Everything built is on one grid through the
## lander, so there are no cables to lay (see docs/prototype-notes.md).
func _balance_power() -> void:
	var supply := LANDER_KW
	var demand := 0.0
	var batteries: Array[Battery] = []
	for m in machines:
		supply += m.power_supply()
		demand += m.power_draw()
		if m is Battery:
			batteries.append(m)
	power_wanted = demand
	power_supplied = supply
	generator_load = clampf(demand / maxf(supply, 0.01), 0.0, 1.0)
	var net := supply - demand
	battery_flow = 0.0
	if net >= 0.0:
		power_ratio = 1.0
		for b in batteries:
			var add := minf(minf(Battery.RATE_KW, net / batteries.size()) * TICK, Battery.CAPACITY_KJ - b.charge)
			b.charge += add
			battery_flow += add / TICK
	else:
		var deficit := -net
		var avail := 0.0
		for b in batteries:
			avail += minf(Battery.RATE_KW, b.charge / TICK)
		var give := minf(deficit, avail)
		if avail > 0.0:
			for b in batteries:
				var share := minf(Battery.RATE_KW, b.charge / TICK) / avail
				b.charge = maxf(0.0, b.charge - give * share * TICK)
		battery_flow = -give
		power_ratio = clampf((supply + give) / maxf(demand, 0.001), 0.0, 1.0)


## A see-through copy of a machine's model for placement previews.
static func make_ghost(def: MachineDef) -> Node3D:
	if def.kind == &"frame":
		var mi := MeshInstance3D.new()
		mi.mesh = Frames.frame_mesh()
		return mi
	var g: Node3D = def.model.instantiate()
	return g


static func set_ghost_color(root: Node, c: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.no_depth_test = false
	_apply_override(root, mat)


static func _apply_override(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_apply_override(c, mat)

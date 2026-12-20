class_name Factory
extends Node3D
## The build grid and everything placed on it.
## Machines are simulation objects (Machine and subclasses) ticked at a fixed
## rate; each has a MachineView child node that only draws it.
##
## The grid is 2 m cells on the horizontal; there is no fixed vertical grid.
## A machine stands on the ground under it, so the ground has to be level
## first: that is what the Grader tool is for.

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
	&"battery": Battery,
	&"assembler": Assembler,
	&"splitter": Splitter,
	&"sorter": Sorter,
}

var terrain: VoxelTerrain
var voxel_tool: VoxelTool
var map: Dictionary = {}          # Vector2i -> Machine
var machines: Array[Machine] = []
var views: Dictionary = {}        # Machine -> MachineView
var _acc := 0.0
var clock: DayCycle

## The lander's own reactor, so a first smelter always runs.
const LANDER_KW := 6.0
## Share of wanted power machines are getting this tick, 0..1.
var power_ratio := 1.0
var power_wanted := 0.0
var power_supplied := 0.0
var generator_load := 0.0
## Positive when batteries are charging, negative when they are carrying the grid.
var battery_flow := 0.0


func setup(t: VoxelTerrain) -> void:
	terrain = t
	voxel_tool = t.get_voxel_tool()
	voxel_tool.channel = VoxelBuffer.CHANNEL_SDF


func machine_at(c: Vector2i) -> Machine:
	return map.get(c)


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
			if map.has(c):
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


func place(def: MachineDef, origin: Vector2i, dir: int, y: float) -> Machine:
	var script: GDScript = kinds.get(def.kind)
	if script == null:
		push_error("Unknown machine kind %s" % def.kind)
		return null
	var m: Machine = script.new(def, self, origin, dir if def.footprint == Vector2i.ONE else 0, y)
	for c in m.cells():
		map[c] = m
	machines.append(m)
	var view := MachineView.new()
	view.machine = m
	add_child(view)
	views[m] = view
	return m


## Takes a machine down and gives back its cost and anything inside it.
func remove(m: Machine) -> void:
	for c in m.cells():
		map.erase(c)
	machines.erase(m)
	var back := m.def.cost.duplicate()
	var held := m.held_items()
	for id in held:
		back[id] = back.get(id, 0) + held[id]
	for id in back:
		GameState.add_item(id, back[id])
	views[m].queue_free()
	views.erase(m)


## Drops a lump of waste rock on top of the spoil heap at `p`.
func add_spoil(p: Vector3) -> void:
	var h = ground_height(p.x, p.z, p.y + 10.0)
	var top: float = h if h != null else p.y
	Digging.add_lump(voxel_tool, Vector3(p.x + randf_range(-0.6, 0.6), top + 0.2, p.z + randf_range(-0.6, 0.6)), 1.25)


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

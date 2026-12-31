class_name Machine
extends RefCounted
## Simulation state of one placed machine. No nodes in here: MachineView reads
## this to draw it, so the factory could run without being seen (or on a server).

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Directions 4 and 5 point up and down. Only belts on frames use them, so a
## line can climb a quarry wall.
const UP := 4
const DOWN := 5
## Items can hop between neighbours whose bases differ by up to this much.
const MAX_STEP := 1.6

var def: MachineDef
var factory: Factory
var cell: Vector2i         # lowest corner cell of the footprint
var dir := 0               # 0 = -Z, 1 = +X, 2 = +Z, 3 = -X
var base_y := 0.0          # ground height it stands on
## Which 2 m layer it sits in. Machines on frames sit exactly on a layer;
## machines on the ground take the nearest one.
var level := 0
var status := ""
var spinning := false      # for views: is it working right now


func _init(d: MachineDef, f: Factory, c: Vector2i, rotation: int, y: float) -> void:
	def = d
	factory = f
	cell = c
	dir = rotation
	base_y = y
	level = level_of(y)


static func level_of(y: float) -> int:
	return floori(y / Factory.CELL + 0.5)


## Its own slot in the 3D build grid (the footprint's corner).
func slot() -> Vector3i:
	return Vector3i(cell.x, level, cell.y)


func slots() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for c in cells():
		out.append(Vector3i(c.x, level, c.y))
	return out


## True when slot `a` is `b`, allowing one layer of slack for machines on
## the ground (graded cells next to each other can straddle a layer line),
## but none along a vertical belt.
func faces(a: Vector3i, b: Vector3i) -> bool:
	if a.x != b.x or a.z != b.z:
		return false
	return a.y == b.y or (dir < UP and absi(a.y - b.y) <= 1)


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in def.footprint.x:
		for z in def.footprint.y:
			out.append(cell + Vector2i(x, z))
	return out


func forward() -> Vector2i:
	return DIRS[dir] if dir < UP else Vector2i.ZERO


func forward3() -> Vector3:
	if dir == UP:
		return Vector3.UP
	if dir == DOWN:
		return Vector3.DOWN
	var f := forward()
	return Vector3(f.x, 0, f.y)


func center() -> Vector3:
	return Vector3((cell.x + def.footprint.x * 0.5) * Factory.CELL, base_y,
		(cell.y + def.footprint.y * 0.5) * Factory.CELL)


func front_cell() -> Vector3i:
	if dir >= UP:
		return Vector3i(cell.x, level + (1 if dir == UP else -1), cell.y)
	var f := forward()
	return Vector3i(cell.x + f.x, level, cell.y + f.y)


func back_cell() -> Vector3i:
	if dir >= UP:
		return Vector3i(cell.x, level + (-1 if dir == UP else 1), cell.y)
	var f := forward()
	return Vector3i(cell.x - f.x, level, cell.y - f.y)


## Offer an item from a neighbouring slot. Returns true if it was taken.
func accept(_item: StringName, _from: Vector3i) -> bool:
	return false


## Hands an item to whatever stands in `to`.
func push(item: StringName, to: Vector3i) -> bool:
	# Straight up or down the same column: exact layers, no step check.
	var vertical := Vector2i(to.x, to.z) in cells() and to.y != level
	var target := factory.machine_at(to, vertical)
	if target == null or target == self:
		return false
	if not vertical and absf(target.base_y - base_y) > MAX_STEP:
		return false
	if not target.accept(item, slot()):
		return false
	if self is Conveyor and not target is Conveyor:
		GameState.stat("machine_fed")
	return true


func tick(_dt: float) -> void:
	pass


## Power this machine wants right now, in kW.
func power_draw() -> float:
	return 0.0


## Power it is putting into the site grid, in kW.
func power_supply() -> float:
	return 0.0


## The player pressed E on it. Returns a line for the HUD.
func interact() -> String:
	return ""


## The player pressed R on it. Returns a line for the HUD, or "" if it has no option.
func alt_interact() -> String:
	return ""


## One or two lines shown when the player looks at it.
func describe() -> String:
	return def.display_name + ("\n" + status if status else "")


## Extra state for saving. Subclasses add their own fields.
func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


static func ids_to_json(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[String(k)] = d[k]
	return out


static func ids_from_json(d) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k in d:
			out[StringName(k)] = int(d[k])
	return out


static func id_list_from_json(a) -> Array[StringName]:
	var out: Array[StringName] = []
	if a is Array:
		for s in a:
			out.append(StringName(s))
	return out


## Items held inside, returned to the player when it is taken down.
func held_items() -> Dictionary:
	return {}


static func _add(d: Dictionary, id: StringName, n: int) -> void:
	d[id] = d.get(id, 0) + n


static func _sum(d: Dictionary) -> int:
	var t := 0
	for k in d:
		t += d[k]
	return t

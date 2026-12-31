class_name SaveGame
extends RefCounted
## One save slot in user://save.
## Terrain edits go into an SQLite file through Voxel Tools' own stream, so only
## the blocks you changed are stored; everything else is regenerated from the seed.
## Progress, the player and every machine go into game.json.

## Folder under user:// for this slot. Tests use their own so a real save is never touched.
static var slot := "save"
static var DIR: String:
	get: return "user://" + slot
static var GAME_FILE: String:
	get: return DIR + "/game.json"
static var WORLD_FILE: String:
	get: return DIR + "/world.sqlite"
const VERSION := 1


static func exists() -> bool:
	return FileAccess.file_exists(GAME_FILE)


static func wipe() -> void:
	for f in [GAME_FILE, GAME_FILE + ".bak", WORLD_FILE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


static func make_stream() -> VoxelStreamSQLite:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var s := VoxelStreamSQLite.new()
	s.database_path = ProjectSettings.globalize_path(WORLD_FILE)
	return s


static func _v3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _to_v3(a, fallback := Vector3.ZERO) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else fallback


## Writes the slot. Returns the terrain tracker so a caller can wait on it.
static func write(main: Node) -> VoxelSaveCompletionTracker:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var p: Player = main.player
	var machines := []
	for m: Machine in main.factory.machines:
		machines.append({
			"id": String(m.def.id), "cell": [m.cell.x, m.cell.y], "dir": m.dir,
			"y": m.base_y, "state": m.save_state()})
	var d := {
		"version": VERSION,
		"game": GameState.save_state(),
		"player": {"pos": _v3(p.global_position), "yaw": p.rotation.y, "pitch": p.camera.rotation.x,
			"tool": int(p.tool), "build_index": p.build_index},
		"hazards": main.hazards.save_state(),
		"clock": main.clock.save_state() if main.clock else {},
		"machines": machines,
		"frames": main.factory.frames.save_state(),
		"objectives": main.objectives.save_state() if main.objectives else {},
		"quakes": main.quakes.save_state() if main.quakes else {},
		"ejecta": main.ejecta.save_state() if main.ejecta else {},
	}
	# Write beside the old file, then swap, keeping the last good copy as a
	# backup, so a crash mid-write never leaves only a broken save.
	var tmp := GAME_FILE + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var abs_game := ProjectSettings.globalize_path(GAME_FILE)
	if FileAccess.file_exists(GAME_FILE) and _parse(GAME_FILE).has("game"):
		DirAccess.copy_absolute(abs_game, abs_game + ".bak")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_game)
	return main.terrain.save_modified_blocks()


## Set when the last read() had to fall back to the backup or found nothing usable.
static var read_problem := ""


static func read() -> Dictionary:
	read_problem = ""
	if not exists():
		return {}
	var d := _parse(GAME_FILE)
	if d.has("game"):
		return d
	var bak := _parse(GAME_FILE + ".bak")
	if bak.has("game"):
		read_problem = "The save was damaged. Loaded the copy from the save before it."
		return bak
	read_problem = "The save is damaged and could not be loaded. It was kept as game.json.broken."
	var abs_game := ProjectSettings.globalize_path(GAME_FILE)
	DirAccess.rename_absolute(abs_game, abs_game + ".broken")
	return {}


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Puts a read slot back into a freshly built world.
static func apply(main: Node, d: Dictionary) -> void:
	GameState.load_state(d.get("game", {}))
	main.factory.frames.load_state(d.get("frames", []))
	for md in d.get("machines", []):
		var def := Db.machine(StringName(md.get("id", "")))
		if def == null:
			continue
		var c: Array = md.get("cell", [0, 0])
		var m: Machine = main.factory.place(def, Vector2i(int(c[0]), int(c[1])), int(md.get("dir", 0)), float(md.get("y", 0.0)))
		if m:
			m.load_state(md.get("state", {}))
	var pd: Dictionary = d.get("player", {})
	var p: Player = main.player
	p.global_position = _to_v3(pd.get("pos"), p.global_position)
	p.look_at_angles(pd.get("yaw", 0.0), pd.get("pitch", 0.0))
	p.build_index = clampi(int(pd.get("build_index", 0)), 0, Db.machines.size() - 1)
	p._set_tool(int(pd.get("tool", 0)) as Player.Tool)
	main.hazards.load_state(d.get("hazards", {}))
	if main.clock:
		main.clock.load_state(d.get("clock", {}))
	if main.objectives:
		main.objectives.load_state(d.get("objectives", {}))
	if main.quakes:
		main.quakes.load_state(d.get("quakes", {}))
	if main.ejecta:
		main.ejecta.load_state(d.get("ejecta", {}))

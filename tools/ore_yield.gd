extends SceneTree
## Headless check: how much of what a hand drill removes under a surface ore
## showing is actually ore. Run: godot --headless --path . -s tools/ore_yield.gd
## Assumes the flat landing site (ground at y = 0).

func _init() -> void:
	# Autoloads (Db) only exist once the tree is running.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var geo = load("res://scripts/world/geology.gd")
	for spot in [["cinderite_ore", Vector3(-16, 0, 6)], ["ferrite_ore", Vector3(0, 0, 0)], ["malachite_ore", Vector3(16, 0, 10)]]:
		var id := StringName(spot[0])
		var showings := 0
		var shallow := 0.0
		var deep := 0.0
		for x in range(-12, 13):
			for z in range(-12, 13):
				var p: Vector3 = spot[1] + Vector3(x, -0.5, z)
				if geo.material_at(p) != id:
					continue
				showings += 1
				shallow += _fraction(geo, id, p + Vector3(0, 0.2, 0), 1.1)
				deep += _column(geo, id, p, 1.1, 3.0)
		print("%s: %d surface cells within 12 m; ore share of a first bite %.0f%%, of a 3 m shaft %.0f%%" % [
			id, showings, 100.0 * shallow / maxf(showings, 1), 100.0 * deep / maxf(showings, 1)])
	quit()


func _fraction(geo, id: StringName, c: Vector3, r: float) -> float:
	var n := 0
	var hit := 0
	for x in range(-2, 3):
		for y in range(-2, 1):
			for z in range(-2, 3):
				var q := c.floor() + Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5)
				if q.y > 0.0 or q.distance_to(c) > r:
					continue
				n += 1
				if geo.material_at(q) == id:
					hit += 1
	return float(hit) / maxf(n, 1)


func _column(geo, id: StringName, top: Vector3, r: float, depth: float) -> float:
	var n := 0
	var hit := 0
	for x in range(-1, 2):
		for z in range(-1, 2):
			if Vector2(x, z).length() > r:
				continue
			var y := -0.5
			while y > -depth:
				n += 1
				if geo.material_at(Vector3(top.x + x, y, top.z + z)) == id:
					hit += 1
				y -= 1.0
	return float(hit) / maxf(n, 1)

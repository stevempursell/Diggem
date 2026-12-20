class_name Geology
extends RefCounted
## The planet's rock, as a pure function of position.
## material_at() is what digging yields; the terrain shader runs the same maths
## (shaders/terrain.gdshader) so the colours in the rock match it exactly.
## If you change one, change the other.

const MAX_ORES := 8


static func _warp(p: Vector3, o: OreDef) -> float:
	var f := o.warp_frequency
	return o.warp_amplitude * 0.5 * (
		sin(f * p.x + 0.6 * sin(f * 0.7 * p.z + o.offset))
		+ sin(f * 1.3 * p.z + 2.1 + o.offset * 0.5))


static func _patch(p: Vector3, o: OreDef) -> float:
	var f := o.patch_frequency
	return sin(p.x * f + o.offset) * sin(p.z * f * 0.8 - o.offset) + 0.3 * sin(p.y * f * 2.0 + o.offset)


static func ore_at(p: Vector3) -> OreDef:
	for o in Db.ores:
		if p.y < o.min_y or p.y > o.max_y:
			continue
		var s := p.dot(o.band_normal.normalized()) + _warp(p, o)
		if fposmod(s + o.offset, o.spacing) < o.thickness and _patch(p, o) > o.patch_threshold:
			return o
	return null


## Item id of the material at a point inside the rock.
static func material_at(p: Vector3) -> StringName:
	var o := ore_at(p)
	return o.item_id if o else &"rock"


static func apply_to_material(m: ShaderMaterial) -> void:
	var band := PackedVector4Array()
	var shape := PackedVector4Array()
	var patch := PackedVector4Array()
	var colors := PackedVector4Array()
	for i in MAX_ORES:
		if i < Db.ores.size():
			var o: OreDef = Db.ores[i]
			var n := o.band_normal.normalized()
			var c := Db.item_color(o.item_id)
			band.append(Vector4(n.x, n.y, n.z, o.spacing))
			shape.append(Vector4(o.thickness, o.offset, o.warp_amplitude, o.warp_frequency))
			patch.append(Vector4(o.patch_frequency, o.patch_threshold, o.min_y, o.max_y))
			colors.append(Vector4(c.r, c.g, c.b, o.glow))
		else:
			band.append(Vector4.ZERO); shape.append(Vector4.ZERO)
			patch.append(Vector4.ZERO); colors.append(Vector4.ZERO)
	m.set_shader_parameter("ore_count", mini(Db.ores.size(), MAX_ORES))
	m.set_shader_parameter("ore_band", band)
	m.set_shader_parameter("ore_shape", shape)
	m.set_shader_parameter("ore_patch", patch)
	m.set_shader_parameter("ore_color", colors)

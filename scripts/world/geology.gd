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


## Rock gets harder with depth: the drill has to be upgraded to go deeper.
## Hardness 1 above HARD_Y[0], 2 above HARD_Y[1], 3 above HARD_Y[2], else 4.
const HARD_Y: Array[float] = [-16.0, -40.0, -70.0]


static func rock_hardness(y: float) -> int:
	for i in HARD_Y.size():
		if y > HARD_Y[i]:
			return i + 1
	return HARD_Y.size() + 1


## How hard the ground at `p` is to cut: its depth, or a harder ore in it.
static func hardness_at(p: Vector3) -> int:
	var h := rock_hardness(p.y)
	var o := ore_at(p)
	return maxi(h, o.hardness) if o else h


## Depth below the surface level of the landing site, as 0..1 toward rich_y.
static func _richness(p: Vector3, o: OreDef) -> float:
	return clampf(p.y / o.rich_y, 0.0, 1.0) if o.rich_y < 0.0 else 1.0


static func ore_at(p: Vector3) -> OreDef:
	for o in Db.ores:
		if p.y < o.min_y or p.y > o.max_y:
			continue
		var k := _richness(p, o)
		var s := p.dot(o.band_normal.normalized()) + _warp(p, o)
		if fposmod(s + o.offset, o.spacing) < lerpf(o.thickness, o.deep_thickness, k) \
				and _patch(p, o) > lerpf(o.patch_threshold, o.deep_patch_threshold, k):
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

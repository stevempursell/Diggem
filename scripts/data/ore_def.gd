class_name OreDef
extends Resource
## One kind of ore body in the planet's geology.
## Ore sits in tilted, warped bands that are broken into patches, so a vein has a
## real shape and volume. Geology.material_at() and the terrain shader both read
## these numbers, so what you see in the rock is exactly what you dig out.

@export var item_id: StringName
## Direction the bands are stacked along. The bands are perpendicular to it.
@export var band_normal := Vector3(0.15, 1.0, 0.1)
## Distance between one band and the next.
@export var spacing := 24.0
## How thick each band is near the surface, and at rich_y and below. Shallow
## deposits are thin scattered patches that run dry; deeper ones are richer.
@export var thickness := 2.5
@export var deep_thickness := 2.5
@export var offset := 0.0
## How far the bands wander up and down, and how quickly.
@export var warp_amplitude := 3.0
@export var warp_frequency := 0.05
## Breaks the bands into patches. A higher threshold means smaller, rarer patches.
@export var patch_frequency := 0.03
@export_range(-1.0, 1.0) var patch_threshold := 0.0
@export_range(-1.0, 1.0) var deep_patch_threshold := 0.0
## Height at which the ore is at its richest (deep values). Above 0 it is at
## its surface values; in between it blends.
@export var rich_y := -36.0
## Only found between these heights.
@export var min_y := -200.0
@export var max_y := 200.0
## How much the ore glows in the rock (0 for none).
@export var glow := 0.0
## Which drill can cut it (1 to 4), like the rock at its depth.
@export var hardness := 1

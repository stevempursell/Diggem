extends Node3D
## A first test of Voxel Tools: rolling blocky ground you can fly over,
## dig into (left click) and build on (right click).
## Everything is built in code so it is easy to read and change.
## Run with `-- --shot=path.png` to save a screenshot after a few seconds and quit.

const AIR := 0
const DIRT := 1
const STONE := 2

var terrain: VoxelTerrain
var voxel_tool: VoxelTool
var camera: Camera3D
var look := Vector2(-0.35, 0.6)  # pitch, yaw in radians
var speed := 12.0


func _ready() -> void:
	_make_world_lighting()
	_make_terrain()
	_make_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_maybe_take_screenshot()


func _make_world_lighting() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.45, 0.62)
	sky_material.sky_horizon_color = Color(0.85, 0.72, 0.58)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.7, 0.6)
	env.fog_density = 0.0015
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.shadow_enabled = true
	add_child(sun)


func _block_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _make_terrain() -> void:
	# Block types live in a library; index 0 is always air.
	var library := VoxelBlockyLibrary.new()
	var air := VoxelBlockyModelEmpty.new()
	var dirt := VoxelBlockyModelCube.new()
	dirt.set_material_override(0, _block_material(Color(0.55, 0.38, 0.24)))
	var stone := VoxelBlockyModelCube.new()
	stone.set_material_override(0, _block_material(Color(0.45, 0.47, 0.5)))
	library.models = [air, dirt, stone]
	library.bake()

	var mesher := VoxelMesherBlocky.new()
	mesher.library = library

	var noise := FastNoiseLite.new()
	noise.frequency = 0.01
	var generator := VoxelGeneratorNoise2D.new()
	generator.channel = VoxelBuffer.CHANNEL_TYPE
	generator.noise = noise
	generator.height_start = -8.0
	generator.height_range = 24.0

	terrain = VoxelTerrain.new()
	terrain.mesher = mesher
	terrain.generator = generator
	terrain.max_view_distance = 128
	add_child(terrain)

	voxel_tool = terrain.get_voxel_tool()
	voxel_tool.channel = VoxelBuffer.CHANNEL_TYPE


func _make_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 30, 0)
	camera.far = 400.0
	add_child(camera)
	# The viewer tells the terrain where to load and mesh blocks.
	var viewer := VoxelViewer.new()
	camera.add_child(viewer)
	_apply_look()


func _apply_look() -> void:
	camera.rotation = Vector3(look.x, look.y, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look.y -= event.relative.x * 0.003
		look.x = clampf(look.x - event.relative.y * 0.003, -1.5, 1.5)
		_apply_look()
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dig()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_place(STONE)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var input := Vector3(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_down", "move_up"),
		Input.get_axis("move_forward", "move_back"))
	camera.position += camera.basis * input * speed * delta


func _aim() -> VoxelRaycastResult:
	return voxel_tool.raycast(camera.global_position, -camera.global_basis.z, 10.0)


func _dig() -> void:
	var hit := _aim()
	if hit:
		voxel_tool.value = AIR
		voxel_tool.do_point(hit.position)


func _place(block: int) -> void:
	var hit := _aim()
	if hit:
		voxel_tool.value = block
		voxel_tool.do_point(hit.previous_position)


func _maybe_take_screenshot() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await get_tree().create_timer(4.0).timeout
			# Blast a crater where the camera looks, to prove editing works.
			var hit := voxel_tool.raycast(camera.global_position, -camera.global_basis.z, 200.0)
			if hit:
				voxel_tool.value = AIR
				voxel_tool.do_sphere(Vector3(hit.position), 6.0)
			await get_tree().create_timer(1.0).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()

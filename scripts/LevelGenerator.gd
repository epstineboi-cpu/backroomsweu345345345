extends Node3D

## Procedural backrooms generator driven by the selected level's theme.
## Reads theme (colors, fog, light, grid size) from the LevelData autoload when
## available, and falls back to Level 0 defaults otherwise.

@export var grid_size: int = 12
@export var cell_size: float = 4.0
@export var wall_height: float = 3.0

# Spots that must stay free of pillars: the player spawn/respawn point and the
# monster's start position (see Main.tscn).
const KEEP_CLEAR: Array[Vector2] = [Vector2(0, 0), Vector2(10, 10)]
const KEEP_CLEAR_RADIUS: float = 5.0

var _wall_color: Color = Color(0.82, 0.74, 0.46)
var _floor_color: Color = Color(0.78, 0.70, 0.42)
var _fog_color: Color = Color(0.9, 0.85, 0.6)
var _fog_density: float = 0.010
var _light_energy: float = 0.6

func _ready() -> void:
	_apply_theme()
	_build()

func _to_color(arr, fallback: Color) -> Color:
	if typeof(arr) == TYPE_ARRAY and arr.size() >= 3:
		return Color(arr[0], arr[1], arr[2])
	return fallback

func _apply_theme() -> void:
	# Pull the current level's theme from the LevelData autoload if present.
	var ld := get_node_or_null("/root/LevelData")
	if ld == null:
		return
	var level: Dictionary = ld.get_current()
	if level.is_empty():
		return
	_wall_color = _to_color(level.get("wall_color", null), _wall_color)
	_floor_color = _to_color(level.get("floor_color", null), _floor_color)
	_fog_color = _to_color(level.get("fog_color", null), _fog_color)
	_fog_density = float(level.get("fog_density", _fog_density))
	_light_energy = float(level.get("light_energy", _light_energy))
	grid_size = int(level.get("grid_size", grid_size))

	# Apply fog/light to the shared WorldEnvironment and DirectionalLight if present.
	var env_node := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if env_node and env_node.environment:
		var env: Environment = env_node.environment
		env.fog_enabled = true
		env.fog_light_color = _fog_color
		env.fog_density = _fog_density
		env.ambient_light_color = _fog_color
		env.ambient_light_energy = clampf(_light_energy, 0.1, 2.0)
	var light := get_node_or_null("../DirectionalLight3D") as DirectionalLight3D
	if light:
		light.light_energy = _light_energy * 0.6

func _make_static_box(pos: Vector3, mesh: Mesh, shape: Shape3D, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(mi)
	body.add_child(col)
	body.position = pos
	return body

func _build() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = _floor_color
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = _wall_color

	var extent: float = grid_size * cell_size
	var half: float = extent / 2.0

	# Floor (solid) and ceiling (visual only).
	var slab := BoxMesh.new()
	slab.size = Vector3(extent, 0.2, extent)
	var slab_shape := BoxShape3D.new()
	slab_shape.size = slab.size
	add_child(_make_static_box(Vector3(0, -0.1, 0), slab, slab_shape, floor_mat))

	var ceiling := MeshInstance3D.new()
	ceiling.mesh = slab
	ceiling.material_override = floor_mat
	ceiling.position.y = wall_height
	add_child(ceiling)

	# Perimeter walls so nobody walks off the edge of the floor.
	var thick := 1.0
	var ns_mesh := BoxMesh.new()
	ns_mesh.size = Vector3(extent + thick * 2.0, wall_height, thick)
	var ns_shape := BoxShape3D.new()
	ns_shape.size = ns_mesh.size
	var ew_mesh := BoxMesh.new()
	ew_mesh.size = Vector3(thick, wall_height, extent)
	var ew_shape := BoxShape3D.new()
	ew_shape.size = ew_mesh.size
	var wy := wall_height / 2.0
	add_child(_make_static_box(Vector3(0, wy, -half - thick / 2.0), ns_mesh, ns_shape, wall_mat))
	add_child(_make_static_box(Vector3(0, wy, half + thick / 2.0), ns_mesh, ns_shape, wall_mat))
	add_child(_make_static_box(Vector3(-half - thick / 2.0, wy, 0), ew_mesh, ew_shape, wall_mat))
	add_child(_make_static_box(Vector3(half + thick / 2.0, wy, 0), ew_mesh, ew_shape, wall_mat))

	# Pillars in a grid to create corridors (one shared mesh/shape for all).
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(cell_size * 0.6, wall_height, cell_size * 0.6)
	var pillar_shape := BoxShape3D.new()
	pillar_shape.size = pillar_mesh.size
	for x in range(1, grid_size, 2):
		for z in range(1, grid_size, 2):
			var px := (x - grid_size / 2.0) * cell_size
			var pz := (z - grid_size / 2.0) * cell_size
			if _is_reserved(px, pz):
				continue
			add_child(_make_static_box(Vector3(px, wy, pz), pillar_mesh, pillar_shape, wall_mat))

func _is_reserved(px: float, pz: float) -> bool:
	for spot in KEEP_CLEAR:
		if Vector2(px, pz).distance_to(spot) < KEEP_CLEAR_RADIUS:
			return true
	return false

extends Label3D

## Billboarded nametag shown above a player. Fades out with distance.

@export var max_distance: float = 25.0

var _camera: Camera3D

func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = false
	fixed_size = true
	pixel_size = 0.0015

func set_player_name(n: String) -> void:
	text = n

func _process(_delta: float) -> void:
	if _camera == null:
		_camera = get_viewport().get_camera_3d()
		if _camera == null:
			return
	var dist := global_position.distance_to(_camera.global_position)
	var a: float = clamp(1.0 - (dist / max_distance), 0.0, 1.0)
	modulate.a = a
	visible = a > 0.02

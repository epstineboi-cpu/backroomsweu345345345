extends Node3D

## Builds a simple procedural "hazmat suit" figure from mesh primitives and a
## basic idle/walk animation. This is a PLACEHOLDER so the game runs without any
## binary art. To use a real model, import a rigged .glb and replace this node
## (keep the animation names "idle" and "walk" and the set_moving() method).
## The figure faces -Z, the same direction the player's camera looks.

var _anim: AnimationPlayer

func _make_part(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = pos
	return mi

func _make_limb(limb_name: String, pivot: Vector3, size: Vector3, color: Color) -> void:
	# A pivot Node3D at the joint so the limb can swing around it.
	var piv := Node3D.new()
	piv.name = limb_name
	piv.position = pivot
	add_child(piv)
	piv.add_child(_make_part(size, Vector3(0, -size.y / 2.0, 0), color))

func _ready() -> void:
	var suit := Color(0.95, 0.85, 0.1)   # hazmat yellow
	var visor := Color(0.15, 0.25, 0.35) # dark visor

	add_child(_make_part(Vector3(0.5, 0.7, 0.3), Vector3(0, 1.1, 0), suit))       # torso
	add_child(_make_part(Vector3(0.35, 0.35, 0.35), Vector3(0, 1.65, 0), suit))   # head
	add_child(_make_part(Vector3(0.28, 0.14, 0.05), Vector3(0, 1.65, -0.18), visor))  # visor (front = -Z)

	_make_limb("LeftArm", Vector3(-0.35, 1.4, 0), Vector3(0.15, 0.6, 0.15), suit)
	_make_limb("RightArm", Vector3(0.35, 1.4, 0), Vector3(0.15, 0.6, 0.15), suit)
	_make_limb("LeftLeg", Vector3(-0.15, 0.75, 0), Vector3(0.18, 0.75, 0.18), suit)
	_make_limb("RightLeg", Vector3(0.15, 0.75, 0), Vector3(0.18, 0.75, 0.18), suit)

	_build_animations()

func _build_animations() -> void:
	_anim = AnimationPlayer.new()
	add_child(_anim)  # AnimationPlayer's default root is its parent (this node)
	var lib := AnimationLibrary.new()

	# Idle: subtle bob via this node's y position.
	var idle := Animation.new()
	idle.length = 2.0
	idle.loop_mode = Animation.LOOP_LINEAR
	var it := idle.add_track(Animation.TYPE_VALUE)
	idle.track_set_path(it, NodePath(".:position:y"))
	idle.track_insert_key(it, 0.0, 0.0)
	idle.track_insert_key(it, 1.0, 0.03)
	idle.track_insert_key(it, 2.0, 0.0)
	lib.add_animation("idle", idle)

	# Walk: swing arms and legs oppositely around their X axis.
	var walk := Animation.new()
	walk.length = 0.8
	walk.loop_mode = Animation.LOOP_LINEAR
	_add_swing_track(walk, "LeftArm", 0.5)
	_add_swing_track(walk, "RightArm", -0.5)
	_add_swing_track(walk, "LeftLeg", -0.5)
	_add_swing_track(walk, "RightLeg", 0.5)
	lib.add_animation("walk", walk)

	_anim.add_animation_library("", lib)
	_anim.play("idle")

func _add_swing_track(anim: Animation, node_name: String, amp: float) -> void:
	var t := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t, NodePath("%s:rotation:x" % node_name))
	anim.track_insert_key(t, 0.0, 0.0)
	anim.track_insert_key(t, 0.2, amp)
	anim.track_insert_key(t, 0.4, 0.0)
	anim.track_insert_key(t, 0.6, -amp)
	anim.track_insert_key(t, 0.8, 0.0)

func set_moving(moving: bool) -> void:
	if _anim == null:
		return
	var target := "walk" if moving else "idle"
	if _anim.current_animation != target:
		_anim.play(target)

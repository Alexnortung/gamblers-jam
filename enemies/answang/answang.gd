class_name Answang
extends CharacterBody3D

enum State { RELOCATE, LURK, RETREAT, STALK, CATCH }

@export var ambush_spots_path: NodePath
@export var stalk_speed: float = 1.7
@export var unseen_speed: float = 3.0
@export var retreat_speed: float = 3.8
## Seconds it keeps running away once scared by the flashlight
@export var retreat_time: float = 1.4
## Speed while being lit by the flashlight, before it gets scared
@export var lit_speed: float = 0.45
@export var stare_hold_time: float = 0.85
@export var catch_distance: float = 1.35
@export var interference_range: float = 9.5
## Flashlight needs at least this much charge to scare it
@export var min_light_charge := 10.3
## Seconds of continuous light before it gets scared
@export var light_time_to_scare := 1.0
## How fast exposure drains when not lit
@export var light_recover_rate := 0.75

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var los_ray: RayCast3D = $LOSRay
@onready var body_pivot: Node3D = $Body
@onready var jumpscare_audio: AudioStreamPlayer = $JumpscareAudio

var state: State = State.RELOCATE
var player: Player = null
var camera: Camera3D = null
var ambush_spots: Array[Marker3D] = []
var state_timer: float = 1.5
var step_timer: float = 0.0
var stare_progress: float = 0.0
var interference: float = 0.0
var retreat_dir: Vector3 = Vector3.ZERO
## Between 0.0 and 1.0, once it reaches 1.0, it means that the answang will get scared
var light_exposure := 0.0

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as Player
	if player:
		camera = player.get_node_or_null("Pivot/Camera3D") as Camera3D
		los_ray.add_exception(player)
	if not ambush_spots_path.is_empty():
		var spots_root := get_node_or_null(ambush_spots_path)
		if spots_root:
			for c in spots_root.get_children():
				if c is Marker3D:
					ambush_spots.append(c)
	_enter_relocate(1.5)

func _physics_process(delta: float) -> void:
	if not player or not camera:
		return
	if state == State.CATCH:
		return

	var dist := global_position.distance_to(player.global_position)
	var has_los := _check_los()
	var cam_dot := _camera_dot()
	var looked_at := has_los and cam_dot > 0.72 and dist < 20.0
	var lit := visible and is_lit_by_flashlight()

	_update_light_exposure(delta, lit)
	_update_interference(dist, looked_at)

	if (state == State.LURK or state == State.STALK) and light_exposure >= 1.0:
		_enter_retreat()

	match state:
		State.RELOCATE:
			state_timer -= delta
			if state_timer <= 0.0:
				_pick_ambush_spot()
		State.LURK:
			_face_player()
			if dist <= catch_distance and has_los:
				_enter_catch()
				return
			# Staring at it in the dark only makes it bolder
			if looked_at and not lit:
				stare_progress += delta
				if stare_progress >= stare_hold_time:
					state = State.STALK
			elif dist < 13.0 and cam_dot < 0.2:
				state = State.STALK
		State.RETREAT:
			state_timer -= delta
			velocity = retreat_dir * retreat_speed
			move_and_slide()
			_update_uncanny_motion(delta, true)
			if state_timer <= 0.0 or not has_los:
				_enter_relocate(randf_range(2.2, 4.8))
		State.STALK:
			if dist <= catch_distance and has_los:
				_enter_catch()
				return
			nav.target_position = player.global_position
			var next_pos := nav.get_next_path_position()
			var move_dir := (next_pos - global_position)
			move_dir.y = 0.0
			if move_dir.length_squared() > 0.001:
				move_dir = move_dir.normalized()
			var speed := stalk_speed
			var light_item := get_flashlight()
			var cranking := light_item != null and light_item.is_cranking
			var light_dead := light_item != null and light_item.charge <= 0.1
			if not looked_at or cranking or light_dead:
				speed = unseen_speed
			elif lit:
				speed = lit_speed
			velocity = move_dir * speed
			move_and_slide()
			if velocity.length_squared() > 0.05:
				var look_target := global_position + Vector3(velocity.x, 0.0, velocity.z)
				look_at(look_target, Vector3.UP)
			_update_uncanny_motion(delta, speed > 0.6)

func _check_los() -> bool:
	los_ray.global_position = global_position + Vector3(0.0, 1.7, 0.0)
	los_ray.target_position = los_ray.to_local(camera.global_position)
	los_ray.force_raycast_update()
	return not los_ray.is_colliding()

func _camera_dot() -> float:
	var to_answang := (global_position + Vector3(0.0, 1.5, 0.0)) - camera.global_position
	var forward := -camera.global_transform.basis.z
	return forward.dot(to_answang.normalized())

func _face_player() -> void:
	var target := Vector3(player.global_position.x, global_position.y, player.global_position.z)
	if global_position.distance_squared_to(target) > 0.01:
		look_at(target, Vector3.UP)

func _enter_relocate(wait_time: float) -> void:
	state = State.RELOCATE
	state_timer = wait_time
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO
	light_exposure = 0.0

func _pick_ambush_spot() -> void:
	var candidates: Array[Marker3D] = []
	for spot in ambush_spots:
		var d := spot.global_position.distance_to(player.global_position)
		if d < 7.5:
			continue
		var dir := (spot.global_position + Vector3(0.0, 1.5, 0.0) - camera.global_position).normalized()
		if (-camera.global_transform.basis.z).dot(dir) < 0.35:
			candidates.append(spot)
	if candidates.is_empty():
		candidates = ambush_spots.duplicate()
	if candidates.is_empty():
		_enter_relocate(2.0)
		return
	var chosen := candidates[randi() % candidates.size()]
	global_position = chosen.global_position
	visible = true
	collision_layer = 16
	stare_progress = 0.0
	state = State.LURK
	_face_player()

func _enter_retreat() -> void:
	state = State.RETREAT
	state_timer = retreat_time
	var away := global_position - player.global_position
	away.y = 0.0
	var side := away.cross(Vector3.UP).normalized() * (-1.0 if randf() < 0.5 else 1.0)
	retreat_dir = (away.normalized() * 0.7 + side * 0.7).normalized()

func _enter_catch() -> void:
	state = State.CATCH
	interference = 1.0
	visible = true
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var light_item := get_flashlight()
	if light_item:
		light_item.charge = 0.0
	var dir := (global_position - player.global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = -player.global_transform.basis.z
	dir = dir.normalized()
	global_position = player.global_position + dir * 0.9
	_face_player()
	jumpscare_audio.play()
	var pivot := player.get_node_or_null("Pivot") as Node3D
	var tw := create_tween()
	var target_yaw := atan2(-dir.x, -dir.z)
	tw.tween_property(player, "rotation:y", target_yaw, 0.12)
	if pivot:
		tw.parallel().tween_property(pivot, "rotation:x", -0.3, 0.12)
	for i in 10:
		tw.tween_property(camera, "position", Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), 0.0), 0.06)
	tw.tween_interval(0.9)
	tw.tween_callback(func(): get_tree().reload_current_scene())

func _update_uncanny_motion(delta: float, moving: bool) -> void:
	if not moving:
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, 8.0 * delta)
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, 8.0 * delta)
		return
	step_timer -= delta
	if step_timer <= 0.0:
		step_timer = randf_range(0.08, 0.16)
		body_pivot.position.y = randf_range(-0.04, 0.06)
		body_pivot.rotation.z = deg_to_rad(randf_range(-5.5, 5.5))

func _update_interference(dist: float, looked_at: bool) -> void:
	if state == State.RELOCATE or not visible:
		interference = 0.0
		return
	var prox := clampf(1.0 - (dist / interference_range), 0.0, 1.0)
	interference = maxf(prox, 0.55 if looked_at else 0.0)

func _update_light_exposure(delta: float, lit: bool) -> void:
	if lit:
		light_exposure = minf(1.0, light_exposure + delta / light_time_to_scare)
	else:
		light_exposure = maxf(0.0, light_exposure - light_recover_rate * delta)

func get_flashlight() -> CrankableFlashlight:
	for item in player.get_all_items():
		if item is CrankableFlashlight:
			return item as CrankableFlashlight
	return null

func is_lit_by_flashlight() -> bool:
	var flashlight := get_flashlight()
	if not flashlight or flashlight.charge < min_light_charge or flashlight.is_jammed:
		return false
	var beam := flashlight.light as SpotLight3D
	var target := global_position + Vector3(0.0, 0.7, 0.0)
	var beam_distance_vector := target - beam.global_position
	if beam_distance_vector.length() > beam.spot_range:
		return false
	if rad_to_deg((-beam.global_basis.z).angle_to(beam_distance_vector)) > beam.spot_angle:
		return false
	## Blocked by a wall? (mask 1 = World)
	var query := PhysicsRayQueryParameters3D.create(beam.global_position, target, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

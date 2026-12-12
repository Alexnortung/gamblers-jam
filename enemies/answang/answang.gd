class_name Answang
extends CharacterBody3D

## Flashlight needs at least this much charge to scare it
@export var min_light_charge := 10.3
## Seconds of continuous light before it gets scared
@export var light_time_to_scare := 1.0
## How fast exposure drains when not lit
@export var light_recover_rate := 0.75
## Player speed below this counts as standing still
@export var still_speed := 0.1

@onready var body: Node3D = $Body
@onready var jumpscare_audio: AudioStreamPlayer = $JumpscareAudio

## Between 0.0 and 1.0, once it reaches 1.0, it means that the answang will get scared
var light_exposure := 0.0
var player: Player = null
var player_still_time := 0.0

func _ready() -> void:
	# currently a quick fix to get the player
	player = get_tree().get_first_node_in_group("player") as Player

func get_flashlight() -> CrankableFlashlight:
	for item in player.get_all_items():
		if item is CrankableFlashlight:
			return item as CrankableFlashlight
	return null

func is_lit_by_flashlight() -> bool:
	var flashlight := get_flashlight()
	if not flashlight or flashlight.charge < min_light_charge or flashlight.is_jammed:
		return false
	var beam := flashlight.light
	var target := global_position + Vector3(0.0, 0.7, 0.0)
	var beam_distance_vector := target - beam.global_position
	if beam_distance_vector.length() > beam.spot_range:
		return false
	if rad_to_deg((-beam.global_basis.z).angle_to(beam_distance_vector)) > beam.spot_angle:
		return false
	## Blocked by a wall? (mask 1 = World)
	var query := PhysicsRayQueryParameters3D.create(beam.global_position, target, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func kill_player() -> void:
	velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var flashlight := get_flashlight()
	if flashlight:
		flashlight.set("charge", 0.0)
	# Jump right in front of the player
	var dir := global_position - player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = -player.global_basis.z
	dir = dir.normalized()
	global_position = player.global_position + dir * 0.9
	look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
	jumpscare_audio.play()
	# Snap the player's view to it and shake the camera, then restart
	var tw := create_tween()
	tw.tween_property(player, "rotation:y", atan2(-dir.x, -dir.z), 0.12)
	tw.parallel().tween_property(player.pivot, "rotation:x", -0.3, 0.12)
	for i in 10:
		tw.tween_property(player.camera, "position", Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), 0.0), 0.06)
	tw.tween_interval(0.9)
	tw.tween_callback(func(): get_tree().reload_current_scene())

func _physics_process(delta: float) -> void:
	if not player:
		return
	if is_lit_by_flashlight():
		light_exposure = minf(1.0, light_exposure + delta / light_time_to_scare)
	else:
		light_exposure = maxf(0.0, light_exposure - light_recover_rate * delta)
	
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	player_still_time = player_still_time + delta if horizontal_speed < still_speed else 0.0

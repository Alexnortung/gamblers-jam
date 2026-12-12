extends CharacterBody3D

enum State { DORMANT, PEEK, INVESTIGATE, AMBUSH, RETREAT, STALK, DISAPPEAR, CATCH }

@export var ambush_spots_path: NodePath
@export var patrol_speed: float = 1.6
@export var stalk_speed: float = 1.8
@export var unseen_speed: float = 2.45
@export var retreat_speed: float = 3.6
@export var stare_hold_time: float = 0.8
@export var catch_distance: float = 1.15
@export var scare_close_distance: float = 2.35
@export var min_chase_before_catch: float = 2.0
@export var interference_range: float = 9.5
@export var max_catches: int = 2

const SCREAM_NORMAL: AudioStream = preload("res://Assets/Audio/sfx/ghost_scream_normal.mp3")
const SCREAM_SCARY: AudioStream = preload("res://Assets/Audio/sfx/ghost_scream_scary.mp3")

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var los_ray: RayCast3D = $LOSRay
@onready var body_pivot: Node3D = $BodyPivot
@onready var head_pivot: Node3D = $BodyPivot/HeadPivot
@onready var dark_particles: CPUParticles3D = $BodyPivot/DarkParticles
@onready var jumpscare_audio: AudioStreamPlayer = $JumpscareAudio
@onready var scare_drop_audio: AudioStreamPlayer = $ScareDropAudio
@onready var chase_audio: AudioStreamPlayer3D = $ChaseAudio
@onready var scream_audio: AudioStreamPlayer3D = $ScreamAudio
@onready var passing_audio: AudioStreamPlayer3D = $PassingAudio

var state: State = State.DORMANT
var player: CharacterBody3D = null
var camera: Camera3D = null
var ambush_spots: Array[Marker3D] = []
var doors: Array[Door] = []
var room_lights: Array[OmniLight3D] = []
var light_base_energies: Dictionary = {}
var void_mats: Array[ShaderMaterial] = []
var generator_node: Node = null
var generator_receiver: ItemReceiver = null

var state_timer: float = 0.0
var dormant_timer: float = 30.0
var omen_timer: float = 14.0
var omen_pulse: float = 0.0
var twitch_timer: float = 1.0
var step_timer: float = 0.0
var stare_progress: float = 0.0
var interference: float = 0.0
var retreat_dir: Vector3 = Vector3.ZERO
var was_looked_at: bool = false
var scare_cooldown: float = 0.0
var scream_cooldown: float = 0.0
var scream_elapsed: float = 0.0
var passing_cooldown: float = 0.0
var grace_timer: float = 3.0
var chase_cooldown: float = 0.0
var stalk_time: float = 0.0
var sight_progress: float = 0.0
var los_memory: float = 0.0
var catch_count: int = 0
var final_hunt: bool = false
var vanish_flash: bool = false
var dissolve_val: float = 0.0
var glitch_val: float = 0.0
var last_fuel_count: int = 0
var had_key: bool = false
var fuel_4_hand_triggered: bool = false
var holding_final_chase: bool = false
var pending_scare_stage: int = 0
var chase_limit_timer: float = 0.0
var stage_seen: bool = false
var stage_safety_timer: float = 0.0

var patrol_target: Vector3 = Vector3.ZERO
var investigate_pos: Vector3 = Vector3.ZERO
var last_known_pos: Vector3 = Vector3.ZERO
var stuck_timer: float = 0.0
var stuck_count: int = 0
var stuck_anchor: Vector3 = Vector3.ZERO

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player:
		camera = player.get_node_or_null("Pivot/Camera3D") as Camera3D
		los_ray.add_exception(player)
	if not ambush_spots_path.is_empty():
		var spots_root := get_node_or_null(ambush_spots_path)
		if spots_root:
			for c in spots_root.get_children():
				if c is Marker3D:
					ambush_spots.append(c)
	var scene_root: Node = self
	while scene_root.get_parent() and scene_root.get_parent() != get_tree().root:
		scene_root = scene_root.get_parent()
	_collect_world_refs(scene_root)
	_collect_void_materials(body_pivot)
	stuck_anchor = global_position
	_enter_dormant(randf_range(24.0, 36.0))

func _physics_process(delta: float) -> void:
	if not player or not camera:
		return
	if state == State.CATCH:
		return

	var dist := global_position.distance_to(player.global_position)
	var has_los := visible and _check_los()
	var cam_dot := _camera_dot()
	var looked_at := visible and has_los and cam_dot > 0.72 and dist < 21.0
	var esc := _escalation()

	scare_cooldown = maxf(0.0, scare_cooldown - delta)
	scream_cooldown = maxf(0.0, scream_cooldown - delta)
	passing_cooldown = maxf(0.0, passing_cooldown - delta)
	grace_timer = maxf(0.0, grace_timer - delta)
	chase_cooldown = maxf(0.0, chase_cooldown - delta)
	omen_pulse = maxf(0.0, omen_pulse - delta)
	_check_objective_triggers()

	if scream_audio and scream_audio.playing:
		scream_elapsed += delta
		if (state == State.DORMANT or state == State.DISAPPEAR) and scream_elapsed > 2.2:
			scream_audio.stop()
	else:
		scream_elapsed = 0.0

	if looked_at and not was_looked_at:
		if _player_light_on() and player.has_method("pulse_scare_fov"):
			player.pulse_scare_fov(4.2)
		if scare_cooldown <= 0.0:
			scare_cooldown = 14.0
			if scare_drop_audio:
				scare_drop_audio.play()
	was_looked_at = looked_at

	if chase_audio:
		var should_chase := state == State.STALK and dist < 28.0
		if should_chase and not chase_audio.playing:
			chase_audio.play()
		elif not should_chase and chase_audio.playing:
			chase_audio.stop()

	var sees_now := visible and _can_see_player(dist, has_los)
	if sees_now:
		sight_progress += delta
	else:
		sight_progress = maxf(0.0, sight_progress - delta * 2.0)
	var spotted_player := sees_now and sight_progress >= (0.25 if final_hunt else 0.45)

	_update_twitch(delta, looked_at or state == State.STALK or vanish_flash)
	_update_visual_fx(delta, looked_at)
	_update_interference(dist, looked_at)

	match state:
		State.DORMANT:
			dormant_timer -= delta
			omen_timer -= delta
			if omen_timer <= 0.0:
				omen_timer = randf_range(9.0, 15.0) if final_hunt else randf_range(14.0, 22.0)
				_trigger_micro_omen()
			if dormant_timer <= 0.0 and grace_timer <= 0.0:
				if pending_scare_stage > 0 and (final_hunt or not _in_hallway_zone(player.global_position)):
					var stg := pending_scare_stage
					pending_scare_stage = 0
					_spawn_stage_scare(stg)
					return
				if not final_hunt and player.global_position.z > 3.5:
					dormant_timer = 4.0
					return
				_spawn_next_encounter()
		State.PEEK:
			state_timer -= delta * (1.0 if has_los else 0.15)
			_face_player()
			if looked_at:
				stare_progress += delta
				if stare_progress >= 0.35:
					body_pivot.rotation.z = 0.0
					_enter_disappear(true)
			elif (has_los and dist < 4.5) or state_timer <= 0.0:
				body_pivot.rotation.z = 0.0
				_enter_disappear(has_los or dist < 11.0)
		State.INVESTIGATE:
			state_timer -= delta
			if not final_hunt and _in_hallway_zone(investigate_pos):
				_enter_dormant(randf_range(26.0, 42.0))
				return
			if chase_cooldown <= 0.0 and spotted_player:
				_enter_stalk(dist < 7.0 or final_hunt)
				return
			var i_speed := (2.05 if final_hunt else lerpf(patrol_speed + 0.15, 1.85, esc))
			_move_along_nav(investigate_pos, i_speed, delta)
			_update_uncanny_motion(delta, true)
			if global_position.distance_to(investigate_pos) < 1.4 or nav.is_navigation_finished() or state_timer <= 0.0:
				_enter_dormant(randf_range(6.0, 10.0) if final_hunt else randf_range(28.0, 44.0))
		State.AMBUSH:
			state_timer -= delta
			_face_player()
			if looked_at:
				stare_progress += delta
				if stare_progress >= stare_hold_time:
					if dist > 8.5 or (not final_hunt and randf() < 0.45):
						_enter_disappear(true)
					elif chase_cooldown <= 0.0 and (final_hunt or not _in_hallway_zone(player.global_position)):
						_enter_stalk(true)
					else:
						_enter_retreat()
			elif grace_timer <= 0.0 and chase_cooldown <= 0.0 and dist < 13.0 and cam_dot < 0.2 and (final_hunt or not _in_hallway_zone(player.global_position)):
				_enter_stalk(false)
			elif state_timer <= 0.0:
				if randf() < 0.4:
					_enter_disappear(false)
				elif dist < 14.0 and grace_timer <= 0.0 and chase_cooldown <= 0.0 and (final_hunt or not _in_hallway_zone(player.global_position)):
					_enter_stalk(final_hunt)
				else:
					_enter_dormant(randf_range(26.0, 42.0))
		State.RETREAT:
			state_timer -= delta
			velocity = retreat_dir * retreat_speed
			move_and_slide()
			_update_uncanny_motion(delta, true)
			if state_timer <= 0.0 or not has_los:
				chase_cooldown = 6.0 if final_hunt else 10.0
				_enter_dormant(randf_range(5.0, 9.0) if final_hunt else randf_range(30.0, 46.0))
		State.DISAPPEAR:
			state_timer -= delta
			if vanish_flash:
				_face_player()
				body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, 12.0 * delta)
				dissolve_val = clampf(dissolve_val + delta * 1.9, 0.0, 1.0)
				glitch_val = 0.85
				interference = maxf(0.0, 0.9 * (1.0 - dissolve_val))
				if state_timer <= 0.0 or dissolve_val >= 0.98:
					vanish_flash = false
					chase_cooldown = 6.0 if final_hunt else 10.0
					_enter_dormant(randf_range(5.5, 9.5) if final_hunt else randf_range(34.0, 52.0))
			elif state_timer <= 0.0:
				chase_cooldown = 6.0 if final_hunt else 10.0
				_enter_dormant(randf_range(5.5, 9.5) if final_hunt else randf_range(34.0, 52.0))
		State.STALK:
			stalk_time += delta
			if not final_hunt and (_in_hallway_zone(player.global_position) or global_position.z > 1.3):
				chase_cooldown = 10.0
				holding_final_chase = false
				chase_limit_timer = 0.0
				_enter_retreat()
				return
			if chase_limit_timer > 0.0:
				if has_los:
					stage_seen = true
				if stage_seen:
					chase_limit_timer -= delta
				stage_safety_timer -= delta
				if chase_limit_timer <= 0.0 or stage_safety_timer <= 0.0:
					holding_final_chase = false
					chase_limit_timer = 0.0
					if player and player.has_method("pulse_scare_fov") and dist < 6.0:
						player.pulse_scare_fov(5.5)
					_enter_disappear(stage_seen or dist < 6.0)
					return
			if _can_catch():
				var req_time := 1.6 if holding_final_chase else min_chase_before_catch
				if grace_timer <= 0.0 and stalk_time >= req_time and dist <= catch_distance and has_los:
					holding_final_chase = false
					chase_limit_timer = 0.0
					_enter_catch()
					return
			elif stalk_time >= 0.65 and dist <= scare_close_distance and has_los:
				chase_limit_timer = 0.0
				if player and player.has_method("pulse_scare_fov"):
					player.pulse_scare_fov(5.5)
				_enter_disappear(true)
				return
			if has_los or chase_limit_timer > 0.0:
				last_known_pos = player.global_position
				los_memory = 3.5 if final_hunt else 2.5
			else:
				los_memory -= delta
				if los_memory <= 0.0:
					chase_cooldown = 6.0 if final_hunt else 10.0
					investigate_pos = last_known_pos
					state = State.INVESTIGATE
					state_timer = 4.0
					return
			var speed := (2.05 if final_hunt else lerpf(stalk_speed, 1.95, esc))
			var light_on := _player_light_on()
			var cranking := final_hunt and _player_is_cranking()
			if stalk_time < 0.7:
				speed *= 0.65
			elif chase_limit_timer > 0.0:
				speed = 1.95 if (dist < 3.5 or (looked_at and light_on)) else 2.55
			elif not looked_at or cranking or not light_on:
				speed = (2.65 if final_hunt else lerpf(unseen_speed, 2.55, esc))
			elif has_los and cam_dot > 0.82 and light_on and dist > 2.6:
				speed = 0.7 if final_hunt else 0.55
			_move_along_nav(last_known_pos, speed, delta)
			_update_uncanny_motion(delta, speed > 0.6)

func _in_hallway_zone(pos: Vector3) -> bool:
	return pos.z > 1.5

func _can_catch() -> bool:
	return final_hunt or holding_final_chase or (generator_receiver != null and generator_receiver.totalFuel > 0 and generator_receiver.acceptedFuel >= generator_receiver.totalFuel)

func hear_noise(pos: Vector3, radius: float) -> void:
	if state == State.CATCH or grace_timer > 0.0:
		return
	if not final_hunt and _in_hallway_zone(pos):
		return
	if state == State.DORMANT or state == State.DISAPPEAR:
		if not final_hunt:
			dormant_timer = maxf(3.5, dormant_timer - 1.2)
			return
		var spots := _spots_near(pos, 8.0, 18.0)
		if not spots.is_empty():
			global_position = spots[randi() % spots.size()].global_position
		else:
			_pick_patrol_target(false)
			global_position = patrol_target
		visible = true
		collision_layer = 16
		dissolve_val = 0.0
		state = State.INVESTIGATE
		investigate_pos = pos
		state_timer = 6.5
		nav.target_position = pos
		return
	var effective_radius := radius * (1.25 if final_hunt else 1.0 + _escalation() * 0.2)
	if global_position.distance_to(pos) > effective_radius:
		return
	investigate_pos = pos
	if state == State.AMBUSH:
		state = State.INVESTIGATE
		state_timer = 6.0
		nav.target_position = investigate_pos
	elif state == State.INVESTIGATE:
		state_timer = maxf(state_timer, 5.0)
		nav.target_position = investigate_pos
	elif state == State.STALK:
		last_known_pos = pos
		los_memory = maxf(los_memory, 3.0)

func _on_generator_activated() -> void:
	final_hunt = true
	holding_final_chase = false
	chase_limit_timer = 0.0
	pending_scare_stage = 0
	grace_timer = maxf(grace_timer, 2.5)
	if state == State.STALK:
		_enter_disappear(false)
	dormant_timer = minf(dormant_timer, 2.5)
	if generator_node is Node3D:
		hear_noise((generator_node as Node3D).global_position, 100.0)

func _check_objective_triggers() -> void:
	if generator_receiver and generator_receiver.acceptedFuel > last_fuel_count:
		last_fuel_count = generator_receiver.acceptedFuel
		if not final_hunt:
			_flicker_light_near(player.global_position, 14.0)
			omen_pulse = 0.65
			if last_fuel_count == 1:
				pending_scare_stage = 1
				if state == State.DORMANT:
					dormant_timer = minf(dormant_timer, randf_range(2.0, 3.2))
			elif last_fuel_count == 2:
				pending_scare_stage = 2
				if state == State.DORMANT:
					dormant_timer = minf(dormant_timer, randf_range(2.0, 3.2))
			elif last_fuel_count == 3:
				pending_scare_stage = 3
				if state == State.DORMANT:
					dormant_timer = minf(dormant_timer, randf_range(2.2, 3.8))
	if not fuel_4_hand_triggered and not final_hunt and generator_receiver and generator_receiver.totalFuel > 0 and generator_receiver.acceptedFuel >= generator_receiver.totalFuel - 1 and player and player.has_method("get_hand_item"):
		for h in [0, 1]:
			var f_item: Node = player.get_hand_item(h)
			if f_item and f_item.is_in_group("fuel"):
				fuel_4_hand_triggered = true
				pending_scare_stage = 4
				omen_pulse = 0.85
				_flicker_light_near(player.global_position, 14.0)
				if state == State.DORMANT:
					dormant_timer = minf(dormant_timer, 1.0)
				elif state == State.STALK:
					pending_scare_stage = 0
					holding_final_chase = true
					chase_limit_timer = 11.0
					if player.has_method("pulse_scare_fov"):
						player.pulse_scare_fov(4.5)
				elif state != State.CATCH:
					pending_scare_stage = 0
					_spawn_stage_scare(4)
				break
	if not had_key and player and player.has_method("get_hand_item"):
		for h in [0, 1]:
			var it: Node = player.get_hand_item(h)
			if it and it.is_in_group("keys"):
				had_key = true
				if state == State.DORMANT and not final_hunt:
					dormant_timer = minf(dormant_timer, randf_range(7.0, 12.0))
				break

func _trigger_micro_omen() -> void:
	var roll := randf()
	if roll < 0.45:
		_flicker_light_near(player.global_position, 14.0)
	elif roll < 0.8 and passing_cooldown <= 0.0:
		var spots := _spots_near(player.global_position, 8.0, 16.0)
		if not spots.is_empty():
			global_position = spots[randi() % spots.size()].global_position
		passing_cooldown = 12.0
		if passing_audio:
			passing_audio.play()
	else:
		omen_pulse = 0.65

func _spawn_stage_scare(stage: int) -> void:
	var min_d := 4.5 if stage <= 2 else (5.5 if stage == 3 else 6.5)
	var max_d := 14.0 if stage <= 3 else 16.0
	var spot := _pick_stage_spot(min_d, max_d, stage == 1)
	if spot:
		global_position = spot.global_position
	stage_seen = false
	if passing_audio:
		passing_audio.play()
	if player and player.has_method("pulse_scare_fov"):
		player.pulse_scare_fov(5.5 if stage == 2 else 4.5)
	if stage == 1:
		holding_final_chase = false
		if _spot_has_los(global_position):
			chase_limit_timer = 0.0
			visible = true
			collision_layer = 16
			dissolve_val = 0.0
			stare_progress = 0.0
			sight_progress = 0.0
			state_timer = 14.0
			state = State.PEEK
			body_pivot.rotation.z = deg_to_rad(18.0 * (-1.0 if randf() < 0.5 else 1.0))
			_face_player()
			_flicker_light_near(global_position, 9.0)
		else:
			chase_limit_timer = 1.2
			stage_safety_timer = 10.0
			var prev_cd := scream_cooldown
			scream_cooldown = 99.0
			_enter_stalk(false)
			scream_cooldown = prev_cd
	elif stage == 2:
		holding_final_chase = false
		chase_limit_timer = 2.0
		stage_safety_timer = 12.0
		if scare_drop_audio:
			scare_drop_audio.play()
		_enter_stalk(false)
	elif stage == 3:
		holding_final_chase = false
		chase_limit_timer = 7.5
		stage_safety_timer = 14.0
		_enter_stalk(true)
	elif stage == 4:
		holding_final_chase = true
		chase_limit_timer = 10.5
		stage_safety_timer = 16.0
		_enter_stalk(true)

func _spot_has_los(pos: Vector3) -> bool:
	if not camera or not los_ray:
		return false
	los_ray.global_position = pos + Vector3(0.0, 1.85, 0.0)
	los_ray.target_position = los_ray.to_local(camera.global_position)
	los_ray.force_raycast_update()
	return not los_ray.is_colliding()

func _pick_stage_spot(min_d: float, max_d: float, prefer_los: bool) -> Marker3D:
	var los_spots: Array[Marker3D] = []
	var near_spots := _spots_near(player.global_position, min_d, max_d)
	if prefer_los:
		for s in near_spots:
			if _spot_has_los(s.global_position):
				los_spots.append(s)
		if not los_spots.is_empty():
			return los_spots[randi() % los_spots.size()]
	if not near_spots.is_empty():
		return near_spots[randi() % near_spots.size()]
	var best_spot: Marker3D = null
	var best_dist := INF
	var farthest_spot: Marker3D = null
	var farthest_dist := -1.0
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		var d := spot.global_position.distance_to(player.global_position)
		if d >= min_d and d < best_dist:
			best_dist = d
			best_spot = spot
		if d > farthest_dist:
			farthest_dist = d
			farthest_spot = spot
	return best_spot if best_spot else farthest_spot

func _spawn_next_encounter() -> void:
	if final_hunt:
		if _try_ambush_behind(9.0, 18.0):
			_enter_stalk(true)
			return
		_enter_dormant(4.0)
		return
	if randf() < 0.42:
		if _enter_peek():
			return
	if _try_ambush_behind(8.5, 16.5):
		return
	_enter_dormant(8.0)

func _enter_peek() -> bool:
	var candidates: Array[Marker3D] = []
	var cam_fwd := -camera.global_transform.basis.z
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		var d := spot.global_position.distance_to(player.global_position)
		if d < 10.5 or d > 20.0:
			continue
		var dir := (spot.global_position + Vector3(0.0, 1.5, 0.0) - camera.global_position).normalized()
		if cam_fwd.dot(dir) > 0.25:
			candidates.append(spot)
	if candidates.is_empty():
		candidates = _spots_near(player.global_position, 10.0, 20.0)
	if candidates.is_empty():
		return false
	var chosen := candidates[randi() % candidates.size()]
	global_position = chosen.global_position
	visible = true
	collision_layer = 16
	dissolve_val = 0.0
	stare_progress = 0.0
	sight_progress = 0.0
	state_timer = 9.0
	state = State.PEEK
	body_pivot.rotation.z = deg_to_rad(18.0 * (-1.0 if randf() < 0.5 else 1.0))
	_face_player()
	_flicker_light_near(global_position, 9.0)
	return true

func _try_ambush_behind(min_d: float, max_d: float) -> bool:
	var candidates: Array[Marker3D] = []
	var cam_fwd := -camera.global_transform.basis.z
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		var d := spot.global_position.distance_to(player.global_position)
		if d < min_d or d > max_d:
			continue
		var dir := (spot.global_position + Vector3(0.0, 1.5, 0.0) - camera.global_position).normalized()
		if cam_fwd.dot(dir) < 0.15:
			candidates.append(spot)
	if candidates.is_empty():
		return false
	var chosen := candidates[randi() % candidates.size()]
	global_position = chosen.global_position
	visible = true
	collision_layer = 16
	dissolve_val = 0.0
	stare_progress = 0.0
	sight_progress = 0.0
	state_timer = 5.0
	state = State.AMBUSH
	body_pivot.rotation.z = 0.0
	_face_player()
	_flicker_light_near(global_position, 9.0)
	if passing_audio and passing_cooldown <= 0.0:
		passing_cooldown = 10.0
		passing_audio.play()
	return true

func _enter_dormant(wait_time: float) -> void:
	state = State.DORMANT
	dormant_timer = minf(wait_time, 1.8) if pending_scare_stage > 0 else wait_time
	holding_final_chase = false
	chase_limit_timer = 0.0
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO
	dissolve_val = 0.0
	glitch_val = 0.0
	sight_progress = 0.0
	body_pivot.rotation.z = 0.0
	if chase_audio and chase_audio.playing:
		chase_audio.stop()

func _enter_disappear(with_scare: bool) -> void:
	state = State.DISAPPEAR
	vanish_flash = with_scare
	state_timer = 0.6 if with_scare else 0.1
	sight_progress = 0.0
	if chase_audio and chase_audio.playing:
		chase_audio.stop()
	if passing_audio:
		passing_audio.play()
	if with_scare and scare_drop_audio and scare_cooldown <= 0.0:
		scare_cooldown = 8.0
		scare_drop_audio.play()

func _enter_stalk(scary: bool) -> void:
	state = State.STALK
	stalk_time = 0.0
	sight_progress = 0.0
	visible = true
	collision_layer = 16
	dissolve_val = 0.0
	body_pivot.rotation.z = 0.0
	last_known_pos = player.global_position
	los_memory = 3.5 if final_hunt else 2.5
	_flicker_light_near(global_position, 9.0)
	if scream_audio and scream_cooldown <= 0.0:
		scream_cooldown = 8.5
		scream_elapsed = 0.0
		var use_scary := scary or final_hunt or catch_count > 0
		scream_audio.stream = SCREAM_SCARY if use_scary else SCREAM_NORMAL
		scream_audio.pitch_scale = randf_range(0.92, 1.03)
		scream_audio.play(1.45 if use_scary else 0.0)

func _enter_retreat() -> void:
	state = State.RETREAT
	state_timer = 1.35
	body_pivot.rotation.z = 0.0
	if chase_audio and chase_audio.playing:
		chase_audio.stop()
	if passing_audio:
		passing_audio.play()
	var away := global_position - player.global_position
	away.y = 0.0
	var side := away.cross(Vector3.UP).normalized() * (-1.0 if randf() < 0.5 else 1.0)
	retreat_dir = (away.normalized() * 0.7 + side * 0.7).normalized()

func _enter_catch() -> void:
	state = State.CATCH
	catch_count += 1
	interference = 1.0
	visible = true
	dissolve_val = 0.0
	body_pivot.rotation.z = 0.0
	if chase_audio and chase_audio.playing:
		chase_audio.stop()
	if scream_audio and scream_audio.playing:
		scream_audio.stop()
	if scare_drop_audio and scare_drop_audio.playing:
		scare_drop_audio.stop()
	if passing_audio and passing_audio.playing:
		passing_audio.stop()
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var light_item: Node = player.get_hand_item(0) if player.has_method("get_hand_item") else null
	if light_item:
		light_item.set("charge", 0.0)
	var dir := global_position - player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = -player.global_transform.basis.z
	dir = dir.normalized()
	global_position = player.global_position + dir * 1.0
	_face_player()
	head_pivot.rotation = Vector3(0.0, 0.0, deg_to_rad(-16.0))
	jumpscare_audio.play()
	var pivot := player.get_node_or_null("Pivot") as Node3D
	var tw := create_tween()
	var target_yaw := atan2(-dir.x, -dir.z)
	tw.tween_property(player, "rotation:y", target_yaw, 0.12)
	if pivot:
		tw.parallel().tween_property(pivot, "rotation:x", 0.12, 0.12)
	for i in 10:
		tw.tween_property(camera, "position", Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), 0.0), 0.06)
	tw.tween_interval(0.75)
	tw.tween_callback(_finish_catch)

func _finish_catch() -> void:
	if catch_count >= max_catches:
		get_tree().reload_current_scene()
		return
	if player and player.has_method("apply_catch_penalty"):
		player.apply_catch_penalty()
	if player:
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
	var farthest: Marker3D = null
	var best_dist := -1.0
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		var d := spot.global_position.distance_to(player.global_position)
		if d > best_dist:
			best_dist = d
			farthest = spot
	if farthest:
		global_position = farthest.global_position
	grace_timer = 12.0
	chase_cooldown = 8.0
	interference = 0.0
	_enter_dormant(randf_range(6.0, 10.0) if final_hunt else randf_range(28.0, 42.0))

func _move_along_nav(target_pos: Vector3, speed: float, delta: float) -> void:
	nav.target_position = target_pos
	var next_pos := nav.get_next_path_position()
	var move_dir := next_pos - global_position
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
	else:
		var fallback := target_pos - global_position
		fallback.y = 0.0
		move_dir = fallback.normalized() if fallback.length_squared() > 0.001 else Vector3.ZERO
	velocity = move_dir * speed
	move_and_slide()
	if velocity.length_squared() > 0.05:
		var look_target := global_position + Vector3(velocity.x, 0.0, velocity.z)
		if global_position.distance_squared_to(look_target) > 0.01:
			look_at(look_target, Vector3.UP)
	_nudge_nearby_door()
	stuck_timer += delta
	if stuck_timer >= 0.9:
		stuck_timer = 0.0
		if global_position.distance_to(stuck_anchor) < 0.25:
			if chase_limit_timer <= 0.0:
				stuck_count += 1
				if stuck_count >= 2:
					stuck_count = 0
					_enter_dormant(4.0 if final_hunt else 18.0)
		else:
			stuck_count = 0
		stuck_anchor = global_position

func _nudge_nearby_door() -> void:
	for d in doors:
		if is_instance_valid(d) and not d.locked and global_position.distance_to(d.global_position) < 2.6:
			d.push_open()

func _can_see_player(dist: float, has_los: bool) -> bool:
	if not has_los or grace_timer > 0.0:
		return false
	if not final_hunt and _in_hallway_zone(player.global_position):
		return false
	var light_on := _player_light_on()
	var detect_range := (16.5 if state == State.STALK or final_hunt else 12.5) if light_on else (8.5 if state == State.STALK else 5.5)
	if dist > detect_range:
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() < 0.001:
		return true
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized().dot(to_player.normalized()) > 0.3 or dist < 3.2

func _spots_near(pos: Vector3, min_d: float, max_d: float) -> Array[Marker3D]:
	var res: Array[Marker3D] = []
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		var d := spot.global_position.distance_to(pos)
		if d >= min_d and d <= max_d:
			res.append(spot)
	return res

func _pick_patrol_target(far_from_player: bool) -> void:
	if ambush_spots.is_empty():
		patrol_target = player.global_position
		return
	var valid_spots: Array[Marker3D] = []
	for spot in ambush_spots:
		if not final_hunt and _in_hallway_zone(spot.global_position):
			continue
		valid_spots.append(spot)
	if valid_spots.is_empty():
		valid_spots = ambush_spots
	var best: Array[Marker3D] = []
	for spot in valid_spots:
		var d := spot.global_position.distance_to(player.global_position)
		if far_from_player and d >= 12.0:
			best.append(spot)
		elif not far_from_player and d >= 7.0 and d <= 20.0:
			best.append(spot)
	if best.is_empty():
		best = valid_spots
	patrol_target = best[randi() % best.size()].global_position

func _flicker_light_near(pos: Vector3, max_range: float) -> void:
	var best_light: OmniLight3D = null
	var best_dist := max_range
	for l in room_lights:
		if not is_instance_valid(l) or not l.visible or l.light_energy <= 0.05:
			continue
		var d := l.global_position.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best_light = l
	if not best_light:
		return
	var base_e := float(light_base_energies.get(best_light.get_instance_id(), best_light.light_energy))
	var tw := best_light.create_tween()
	tw.tween_property(best_light, "light_energy", base_e * 0.1, 0.08)
	tw.tween_property(best_light, "light_energy", base_e * 0.75, 0.07)
	tw.tween_property(best_light, "light_energy", base_e * 0.05, 0.12)
	tw.tween_property(best_light, "light_energy", base_e, 0.25)

func _player_light_on() -> bool:
	var light_item: Node = player.get_hand_item(0) if player.has_method("get_hand_item") else null
	return light_item != null and float(light_item.get("charge")) > 0.25 and not bool(light_item.get("is_jammed"))

func _player_is_cranking() -> bool:
	var light_item: Node = player.get_hand_item(0) if player.has_method("get_hand_item") else null
	return light_item != null and bool(light_item.get("is_cranking"))

func _escalation() -> float:
	if final_hunt:
		return 1.0
	if generator_receiver and generator_receiver.totalFuel > 0:
		return clampf(float(generator_receiver.acceptedFuel) / float(generator_receiver.totalFuel), 0.0, 0.9)
	return 0.0

func _check_los() -> bool:
	los_ray.global_position = global_position + Vector3(0.0, 1.85, 0.0)
	los_ray.target_position = los_ray.to_local(camera.global_position)
	los_ray.force_raycast_update()
	return not los_ray.is_colliding()

func _camera_dot() -> float:
	var to_ghost := (global_position + Vector3(0.0, 1.65, 0.0)) - camera.global_position
	var forward := -camera.global_transform.basis.z
	return forward.dot(to_ghost.normalized())

func _face_player() -> void:
	var target := Vector3(player.global_position.x, global_position.y, player.global_position.z)
	if global_position.distance_squared_to(target) > 0.01:
		look_at(target, Vector3.UP)

func _collect_world_refs(n: Node) -> void:
	if not n:
		return
	if n is Door:
		doors.append(n)
	elif n is OmniLight3D and n.get_parent() and n.get_parent().name == "Lighting":
		room_lights.append(n)
		light_base_energies[n.get_instance_id()] = n.light_energy
	elif n.has_signal("activated"):
		generator_node = n
		generator_receiver = ItemReceiver.find_on(n)
		if not n.activated.is_connected(_on_generator_activated):
			n.activated.connect(_on_generator_activated)
	for c in n.get_children():
		_collect_world_refs(c)

func _collect_void_materials(n: Node) -> void:
	if not n:
		return
	if n is MeshInstance3D:
		var mesh_inst := n as MeshInstance3D
		if mesh_inst.mesh:
			for i in mesh_inst.mesh.get_surface_count():
				var mat: Material = mesh_inst.mesh.surface_get_material(i)
				if mat is ShaderMaterial and not void_mats.has(mat):
					void_mats.append(mat)
	for c in n.get_children():
		_collect_void_materials(c)

func set_warmup(active: bool, pos: Vector3) -> void:
	global_position = pos
	if active:
		set_physics_process(false)
		visible = true
		dissolve_val = 0.25
		glitch_val = 0.55
		_face_player()
		for mat in void_mats:
			mat.set_shader_parameter("glitch_amount", glitch_val)
			mat.set_shader_parameter("dissolve", dissolve_val)
		if dark_particles:
			dark_particles.emitting = true
		return
	set_physics_process(true)
	_enter_dormant(randf_range(24.0, 36.0))
	for mat in void_mats:
		mat.set_shader_parameter("glitch_amount", 0.0)
		mat.set_shader_parameter("dissolve", 0.0)

func _update_visual_fx(delta: float, looked_at: bool) -> void:
	var target_glitch := 0.08
	if vanish_flash:
		target_glitch = 0.85
	elif looked_at and _player_light_on():
		target_glitch = 0.55
	elif state == State.STALK:
		target_glitch = 0.25
	if not vanish_flash:
		dissolve_val = lerpf(dissolve_val, 0.0, 10.0 * delta)
	glitch_val = lerpf(glitch_val, target_glitch, 12.0 * delta)
	for mat in void_mats:
		mat.set_shader_parameter("glitch_amount", glitch_val)
		mat.set_shader_parameter("dissolve", dissolve_val)
	if dark_particles:
		dark_particles.emitting = visible and dissolve_val < 0.7

func _update_twitch(delta: float, intense: bool) -> void:
	twitch_timer -= delta * (2.6 if intense else 1.0)
	if twitch_timer <= 0.0:
		twitch_timer = randf_range(0.14, 0.5) if intense else randf_range(0.8, 2.0)
		var roll := deg_to_rad(randf_range(-34.0, 34.0))
		var yaw := deg_to_rad(randf_range(-20.0, 20.0))
		var pitch := deg_to_rad(randf_range(-12.0, 16.0))
		head_pivot.rotation = Vector3(pitch, yaw, roll)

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
	if not visible:
		interference = 0.22 if omen_pulse > 0.0 else 0.0
		return
	var prox := clampf(1.0 - (dist / interference_range), 0.0, 1.0)
	interference = maxf(prox, 0.55 if looked_at else 0.0)

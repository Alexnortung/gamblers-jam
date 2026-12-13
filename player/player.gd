extends CharacterBody3D

const WIN_SCENE: PackedScene = preload("res://Scene/ui/win_screen.tscn")

enum Hand {
	Left,
	Right
}

# How fast the player moves in meters per second.
@export var SPEED = 2.5 # 1.4 is approximately 5km/h so it should be pretty natural walking speed. But for testing, lets have it a bit higher
@export var JUMP_VELOCITY = 4.5
@export var mouse_sensitivity = 0.0005

@export var left_starting_item: ItemData = null
@export var right_starting_item: ItemData = null

@onready var pivot: Node3D = $Pivot
@onready var camera: Camera3D = $Pivot/Camera3D
@onready var left_hand_slot = $Pivot/Camera3D/LeftHand
@onready var right_hand_slot = $Pivot/Camera3D/RightHand
@onready var ray: RayCast3D = $Pivot/Camera3D/RayCast3D
@onready var interact_text: Label = $CanvasLayer/Control/InteractText
@onready var horror_overlay: ColorRect = $CanvasLayer/Control/HorrorOverlay
@onready var footsteps_audio: AudioStreamPlayer3D = $FootstepsAudio
@onready var label: Label = $CanvasLayer/Control/Label
@onready var task_text: Label = $CanvasLayer/Control/TaskText

var dragged_door: Node = null
var bob_time: float = 0.0
var bob_blend: float = 0.0
var mouse_sway: Vector2 = Vector2.ZERO
var footstep_pos: float = 0.0
var base_left_pos: Vector3 = Vector3.ZERO
var base_right_pos: Vector3 = Vector3.ZERO
var ghost: Node = null
var overlay_mat: ShaderMaterial = null
var stagger_timer: float = 0.0
var wounded: bool = false
var noise_timer: float = 0.0
var fov_kick: float = 0.0
var warmup_step: int = -1
var warmup_curtain: ColorRect = null
var warmup_saved_pos: Vector3 = Vector3.ZERO
var warmup_saved_rot_y: float = 0.0
var warmup_saved_pivot_x: float = 0.0
var warmup_saved_ghost_pos: Vector3 = Vector3.ZERO
var gen_door: Door = null
var exit_door: Door = null
var generator_node: Node = null
var gen_receiver: ItemReceiver = null
var current_task: String = ""
var has_escaped: bool = false


func _physics_process(delta: float) -> void:
	if warmup_step >= 0:
		return
	label.text = "FPS : " + str(Engine.get_frames_per_second())
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	stagger_timer = maxf(0.0, stagger_timer - delta)
	noise_timer = maxf(0.0, noise_timer - delta)
	var move_speed: float = float(SPEED) * (0.52 if stagger_timer > 0.0 else 1.0)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)
	
	move_and_slide()

	if not has_escaped and exit_door and not exit_door.locked and global_position.z > exit_door.global_position.z + 0.35:
		_trigger_win()
		return

	var crank_bob := 0.0
	var left_item := get_hand_item(Hand.Left)
	if left_item and left_item.get("is_cranking") and not left_item.get("is_jammed"):
		crank_bob = sin(Time.get_ticks_msec() * 0.007) * 0.008

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var moving := is_on_floor() and horiz_speed > 0.15
	var speed_ratio := clampf(horiz_speed / SPEED, 0.0, 1.2)
	bob_blend = lerpf(bob_blend, 1.0 if moving else 0.0, 6.5 * delta)
	if moving:
		bob_time += delta * 9.0 * speed_ratio
	if footsteps_audio:
		if moving:
			if not footsteps_audio.playing:
				if footsteps_audio.stream and footstep_pos >= footsteps_audio.stream.get_length() - 0.15:
					footstep_pos = 0.0
				footsteps_audio.play(footstep_pos)
		elif footsteps_audio.playing:
			footstep_pos = footsteps_audio.get_playback_position()
			footsteps_audio.stop()
	if moving and noise_timer <= 0.0:
		noise_timer = 0.55
		_emit_noise(global_position, 8.5)
	if left_item and left_item.get("is_cranking") and not left_item.get("is_jammed") and ghost and bool(ghost.get("final_hunt")) and noise_timer <= 0.0:
		noise_timer = 0.75
		_emit_noise(global_position, 14.0)

	var breath := sin(Time.get_ticks_msec() * 0.0017) * 0.011 * (1.0 - bob_blend * 0.6)
	var step_x := cos(bob_time * 0.5)
	var step_y := sin(bob_time)
	var cam_target_pos := Vector3(
		step_x * 0.042 * bob_blend,
		step_y * 0.055 * bob_blend + breath + crank_bob,
		-absf(step_x) * 0.015 * bob_blend
	)
	var cam_target_rot := Vector3(
		sin(bob_time - 0.5) * 0.014 * bob_blend + breath * 0.5 + mouse_sway.y * 0.35,
		step_x * 0.012 * bob_blend,
		step_x * 0.022 * bob_blend - input_dir.x * 0.024 + mouse_sway.x * 0.45 + crank_bob * 1.4
	)
	camera.position = camera.position.lerp(cam_target_pos, 7.5 * delta)
	camera.rotation = camera.rotation.lerp(cam_target_rot, 7.0 * delta)
	fov_kick = lerpf(fov_kick, 0.0, 5.0 * delta)
	camera.fov = lerpf(camera.fov, 64.0 - fov_kick, 10.0 * delta)

	mouse_sway = mouse_sway.lerp(Vector2.ZERO, 8.0 * delta)
	var hand_offset := Vector3(
		mouse_sway.x - step_x * 0.01 * bob_blend,
		mouse_sway.y - step_y * 0.014 * bob_blend,
		0.0
	)
	left_hand_slot.position = left_hand_slot.position.lerp(base_left_pos + hand_offset, 10.0 * delta)
	right_hand_slot.position = right_hand_slot.position.lerp(base_right_pos + hand_offset, 10.0 * delta)

	if overlay_mat:
		var t := float(ghost.get("interference")) if ghost else 0.0
		var base_vig := 0.84 if wounded else 0.62
		var base_grain := 0.035 if wounded else 0.015
		overlay_mat.set_shader_parameter("vignette_strength", lerpf(base_vig, 0.98, t))
		overlay_mat.set_shader_parameter("grain_strength", lerpf(base_grain, 0.085, t))
	
	if dragged_door:
		interact_text.text = ""
		if global_position.distance_to(dragged_door.global_position) > 3.0:
			dragged_door.stop_drag()
			dragged_door = null
		return
	
	if ray.is_colliding():
		var collider := ray.get_collider()
		if ray.is_colliding() and collider.is_in_group("door"):
			var door := Door.find_from(collider)
			if door:
				if door.locked:
					interact_text.text = door.lock_prompt
				else:
					interact_text.text = "Drag To Open"
		elif ray.is_colliding() and collider is Item:
			interact_text.text = "[Click] Pick up"
		else:
			var item_receiver := ItemReceiver.find_on(collider)
			if item_receiver and item_receiver.enabled:
				interact_text.text = item_receiver.prompt if _find_item_for(item_receiver) else item_receiver.missing_item_prompt
			else:
				interact_text.text = ""
	else:
		interact_text.text = ""

func _ready() -> void:
	base_left_pos = left_hand_slot.position
	base_right_pos = right_hand_slot.position
	ghost = get_tree().get_first_node_in_group("ghost")
	if horror_overlay:
		overlay_mat = horror_overlay.material as ShaderMaterial
	# Capture mouse by default. So that the player doesn't have to click before being able to turn camera
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	if left_starting_item:
		var item = left_starting_item.scene.instantiate() as Item
		equip_item(item, Hand.Left)
	if right_starting_item:
		var item = right_starting_item.scene.instantiate() as Item
		equip_item(item, Hand.Right)
	_setup_task_refs()
	_update_task_text()
	_start_warmup()

func _start_warmup() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		warmup_curtain = ColorRect.new()
		warmup_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
		warmup_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
		warmup_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var loading_lbl := Label.new()
		loading_lbl.text = "Loading..."
		loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		loading_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		loading_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		loading_lbl.add_theme_font_size_override("font_size", 28)
		loading_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 0.85))
		warmup_curtain.add_child(loading_lbl)
		canvas.add_child(warmup_curtain)
	warmup_saved_pos = global_position
	warmup_saved_rot_y = rotation.y
	warmup_saved_pivot_x = pivot.rotation.x
	if ghost is Node3D:
		warmup_saved_ghost_pos = (ghost as Node3D).global_position
	warmup_step = 0
	set_process(true)

func _process(_delta: float) -> void:
	if warmup_step < 0:
		set_process(false)
		return
	warmup_step += 1
	match warmup_step:
		1:
			global_position = Vector3(-2.0, 0.04, -5.0)
			rotation.y = 0.0
			pivot.rotation.x = 0.0
			camera.fov = 120.0
			if ghost and ghost.has_method("set_warmup"):
				ghost.set_warmup(true, Vector3(-2.0, 0.04, -8.5))
		2:
			rotation.y = PI
		3:
			global_position = Vector3(17.0, 0.04, -10.5)
			rotation.y = 0.0
			if ghost and ghost.has_method("set_warmup"):
				ghost.set_warmup(true, Vector3(17.0, 0.04, -13.2))
		4:
			camera.fov = 64.0
			global_position = warmup_saved_pos
			rotation.y = warmup_saved_rot_y
			pivot.rotation.x = warmup_saved_pivot_x
			if ghost and ghost.has_method("set_warmup"):
				ghost.set_warmup(false, warmup_saved_ghost_pos)
			var left_item := get_hand_item(Hand.Left)
			if left_item and left_item.get("max_charge") != null:
				left_item.set("charge", left_item.get("max_charge"))
			warmup_step = -1
			set_process(false)
			if warmup_curtain:
				var tw := create_tween()
				tw.tween_property(warmup_curtain, "modulate:a", 0.0, 0.45)
				tw.tween_callback(warmup_curtain.queue_free)
		

func get_hand_slot(hand: Hand) -> Marker3D:
	match hand:
		Hand.Left:
			return left_hand_slot
		Hand.Right:
			return right_hand_slot
	return null

func equip_item(item: Item, hand: Hand) -> void:
	# TODO: ensure that you cannot equip an item, if you already hold one
	var hand_slot = get_hand_slot(hand)
	if item.get_parent():
		# Already in the tree, e.g. picked up from the world
		item.reparent(hand_slot)
	else:
		hand_slot.add_child(item)
	if item.move_tween:
		item.move_tween.kill()
	item.freeze = true
	item.collision_layer = 0
	item.collision_mask = 0
	item.move_tween = item.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	item.move_tween.tween_property(item, "position", Vector3.ZERO, 0.25)
	item.move_tween.tween_property(item, "rotation", Vector3.ZERO, 0.25)
	_update_task_text()

# Returns the item that is in the given hand. If there is no item, it returns null
func get_hand_item(hand: Hand) -> Item:
	var slot := get_hand_slot(hand)
	if slot.get_child_count() == 0:
		return null
	return slot.get_child(0) as Item

func use_equipped_item():
	var left_hand_item := get_hand_item(Hand.Left)
	var right_hand_item := get_hand_item(Hand.Right)
	
	if left_hand_item and right_hand_item:
		# Which one should we use???
		pass
	elif left_hand_item:
		left_hand_item.use_other_hand()
	elif right_hand_item:
		right_hand_item.use_other_hand()

func drop_item():
	# If there is an item in right hand drop that, else drop the item in left hand
	var hand := Hand.Right if get_hand_item(Hand.Right) else Hand.Left
	var item := get_hand_item(hand)
	if not item:
		return
	item.reparent(get_parent())
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.freeze = false
	if item.move_tween:
		item.move_tween.kill()
	item.set_default_collision()
	_update_task_text()

func pickup_item(item: Item) -> void:
	var left_hand_item = get_hand_item(Hand.Left)
	if not left_hand_item:
		equip_item(item, Hand.Left)
		return
	var right_hand_item = get_hand_item(Hand.Right)
	if not right_hand_item:
		equip_item(item, Hand.Right)
		return

func _find_item_for(receiver: ItemReceiver) -> Item:
	for hand in [Hand.Right, Hand.Left]:
		var item := get_hand_item(hand)
		if receiver.accepts(item):
			return item
	return null
	

func _unhandled_input(event: InputEvent) -> void:
	if warmup_step >= 0:
		return
	if event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var target := ray.get_collider() if ray.is_colliding() else null
		if target:
			if target.is_in_group("door"):
				var door = Door.find_from(target)
				if door and door.has_method("start_drag") and door.locked and door.key_id:
					for hand in [Hand.Right, Hand.Left]:
						var item := get_hand_item(hand)
						if item and item.is_in_group("keys") and item.get("key_id") == door.key_id:
							door.unlock()
							door.key_id = ""
							if item.get_parent():
								item.get_parent().remove_child(item)
							item.queue_free()
							_update_task_text()
							break
				if door and door.has_method("start_drag"):
					_emit_noise(door.global_position, 14.5)
					if door.locked:
						door.rattle()
					else:
						dragged_door = door
						dragged_door.start_drag()
			elif target is Item:
				pickup_item(target)
			else:
				var receiver := ItemReceiver.find_on(target)
				if receiver:
					var item := _find_item_for(receiver)
					if item:
						receiver.receive(item)
	elif event.is_action_released("interact") and dragged_door:
		dragged_door.stop_drag()
		dragged_door = null
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if dragged_door:
			dragged_door.drag(event.screen_relative.x)
		else:
			mouse_sway = (mouse_sway + Vector2(-event.screen_relative.x, event.screen_relative.y) * 0.0008).clamp(Vector2(-0.04, -0.04), Vector2(0.04, 0.04))
			# Left/right turns the whole body
			rotate_y(-event.screen_relative.x * mouse_sensitivity)
			# Up/down only tilts the head, which also tilts the camera
			pivot.rotate_x(-event.screen_relative.y * mouse_sensitivity)
			# Make sure the head can't turn all the way around
			pivot.rotation.x = clampf(pivot.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event.is_action_pressed("ui_cancel"):
		if dragged_door:
			dragged_door.stop_drag()
			dragged_door = null
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("drop_item"):
		drop_item()
	elif event.is_action_pressed("use_item"):
		use_equipped_item()

func apply_catch_penalty() -> void:
	wounded = true
	stagger_timer = 3.2
	var light_item := get_hand_item(Hand.Left)
	if light_item:
		light_item.set("charge", 0.0)
	if overlay_mat:
		overlay_mat.set_shader_parameter("vignette_strength", 0.84)
		overlay_mat.set_shader_parameter("grain_strength", 0.035)

func pulse_scare_fov(amount: float = 4.5) -> void:
	fov_kick = maxf(fov_kick, amount)

func _setup_task_refs() -> void:
	var scene_root: Node = self
	while scene_root.get_parent() and scene_root.get_parent() != get_tree().root:
		scene_root = scene_root.get_parent()
	_collect_task_refs(scene_root)

func _collect_task_refs(n: Node) -> void:
	if not n:
		return
	if n is Door and n.get_parent() and n.get_parent().name == "GeneratorRoom":
		gen_door = n as Door
	elif n is Door and n.name == "ExitDoor":
		exit_door = n as Door
	#elif n is WorldEnvironment:
		#var we := n as WorldEnvironment
		#if we.environment:
			#we.environment.glow_enabled = false
	elif n.has_signal("activated"):
		generator_node = n
		gen_receiver = ItemReceiver.find_on(n)
		if gen_receiver and not gen_receiver.item_received.is_connected(_on_task_item_received):
			gen_receiver.item_received.connect(_on_task_item_received)
		if not n.activated.is_connected(_on_task_event):
			n.activated.connect(_on_task_event)
	for c in n.get_children():
		_collect_task_refs(c)

func _on_task_item_received(_item: Item) -> void:
	call_deferred("_update_task_text")

func _on_task_event() -> void:
	call_deferred("_update_task_text")

func _has_hand_group(grp: StringName) -> bool:
	for h in [Hand.Left, Hand.Right]:
		var it := get_hand_item(h)
		if it and it.is_in_group(grp):
			return true
	return false

func _update_task_text() -> void:
	if not task_text:
		return
	var next_task := ""
	var fuel_cur := gen_receiver.acceptedFuel if gen_receiver else 0
	var fuel_tot := gen_receiver.totalFuel if gen_receiver else 4
	var gen_done := generator_node != null and bool(generator_node.get("_activated"))
	if gen_door and gen_door.locked:
		next_task = "Unlock the generator room door" if _has_hand_group(&"keys") else "Find the key to unlock the generator room"
	elif not gen_done:
		next_task = ("Put battery in the generator (%d/%d)" if _has_hand_group(&"fuel") else "Find batteries to power the generator (%d/%d)") % [fuel_cur, fuel_tot]
	elif not _has_hand_group(&"document"):
		next_task = "Pick up the document and escape"
	else:
		next_task = "Escape through the Exit Door"
	if next_task == current_task:
		return
	current_task = next_task
	task_text.text = next_task
	task_text.modulate.a = 0.0
	var tw := task_text.create_tween()
	tw.tween_property(task_text, "modulate:a", 1.0, 0.3)

func _trigger_win() -> void:
	has_escaped = true
	if dragged_door:
		dragged_door.stop_drag()
		dragged_door = null
	if footsteps_audio and footsteps_audio.playing:
		footsteps_audio.stop()
	set_physics_process(false)
	set_process_unhandled_input(false)
	if ghost:
		ghost.set_physics_process(false)
	if interact_text:
		interact_text.text = ""
	var canvas := get_node_or_null("CanvasLayer")
	if canvas:
		var fade := ColorRect.new()
		fade.color = Color(0.0, 0.0, 0.0, 0.0)
		fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(fade)
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, 0.55)
		tw.tween_callback(_finish_win)
	else:
		_finish_win()

func _finish_win() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_packed(WIN_SCENE)

func _emit_noise(pos: Vector3, radius: float) -> void:
	if ghost and ghost.has_method("hear_noise"):
		ghost.hear_noise(pos, radius)

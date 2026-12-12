class_name Player
extends CharacterBody3D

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
@onready var task_tracker := $CanvasLayer/TaskTracker

@export var task_manager: TaskManager

var dragged_door: Node = null
var bob_time: float = 0.0
var mouse_sway: Vector2 = Vector2.ZERO
var base_pivot_y: float = 0.0
var base_left_pos: Vector3 = Vector3.ZERO
var base_right_pos: Vector3 = Vector3.ZERO
var ghost: Node = null
var overlay_mat: ShaderMaterial = null


func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)
	
	move_and_slide()

	var crank_bob := 0.0
	var left_item := get_hand_item(Hand.Left)
	if left_item and left_item.get("is_cranking") and not left_item.get("is_jammed"):
		crank_bob = sin(Time.get_ticks_msec() * 0.007) * 0.008

	if direction and is_on_floor():
		bob_time += delta * 8.5
		pivot.position.y = lerpf(pivot.position.y, base_pivot_y + sin(bob_time) * 0.035 + crank_bob, 10.0 * delta)
		camera.rotation.z = lerpf(camera.rotation.z, -input_dir.x * 0.018 + crank_bob * 1.4, 8.0 * delta)
	else:
		var breath := sin(Time.get_ticks_msec() * 0.0018) * 0.008
		pivot.position.y = lerpf(pivot.position.y, base_pivot_y + breath + crank_bob, 5.0 * delta)
		camera.rotation.z = lerpf(camera.rotation.z, crank_bob * 1.4, 8.0 * delta)

	mouse_sway = mouse_sway.lerp(Vector2.ZERO, 10.0 * delta)
	var hand_bob := sin(bob_time) * 0.012 if direction and is_on_floor() else 0.0
	var hand_offset := Vector3(mouse_sway.x, mouse_sway.y + hand_bob, 0.0)
	left_hand_slot.position = left_hand_slot.position.lerp(base_left_pos + hand_offset, 12.0 * delta)
	right_hand_slot.position = right_hand_slot.position.lerp(base_right_pos + hand_offset, 12.0 * delta)

	if overlay_mat:
		var t := float(ghost.get("interference")) if ghost else 0.0
		overlay_mat.set_shader_parameter("vignette_intensity", lerpf(0.35, 0.85, t))
		overlay_mat.set_shader_parameter("grain_amount", lerpf(0.035, 0.11, t))
	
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
	task_tracker.task_manager = task_manager
	base_pivot_y = pivot.position.y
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
	Events.item_picked_up.emit(item)
	item.freeze = true
	item.collision_layer = 0
	item.collision_mask = 0
	item.move_tween = item.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	item.move_tween.tween_property(item, "position", Vector3.ZERO, 0.25)
	item.move_tween.tween_property(item, "rotation", Vector3.ZERO, 0.25)

# Returns the item that is in the given hand. If there is no item, it returns null
func get_hand_item(hand: Hand) -> Item:
	var slot := get_hand_slot(hand)
	if slot.get_child_count() == 0:
		return null
	return slot.get_child(0) as Item

func get_all_items() -> Array[Item]:
	var left_hand_item := get_hand_item(Hand.Left)
	var right_hand_item := get_hand_item(Hand.Right)
	var items: Array[Item] = []
	items.assign([get_hand_item(Hand.Left), get_hand_item(Hand.Right)].filter(func(item): return item != null))
	return items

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
	if event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var target := ray.get_collider() if ray.is_colliding() else null
		if target:
			if target.is_in_group("door"):
				var door = Door.find_from(target)
				if door and door.has_method("start_drag") and not door.locked:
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

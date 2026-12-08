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
@onready var left_hand_slot = $Pivot/Camera3D/LeftHand
@onready var right_hand_slot = $Pivot/Camera3D/RightHand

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

func _ready() -> void:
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
	item.freeze = true
	item.collision_layer = 0
	item.collision_mask = 0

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
	item.set_default_collision()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Left/right turns the whole body
		rotate_y(-event.screen_relative.x * mouse_sensitivity)
		# Up/down only tilts the head, which also tilts the camera
		pivot.rotate_x(-event.screen_relative.y * mouse_sensitivity)
		# Make sure the head can't turn all the way around
		pivot.rotation.x = clampf(pivot.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("drop_item"):
		drop_item()
	elif event.is_action_pressed("use_item"):
		use_equipped_item()

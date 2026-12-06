extends CharacterBody3D

# How fast the player moves in meters per second.
@export var SPEED = 1.4 # 1.4 is approximately 5km/h so it should feel pretty natural
@export var JUMP_VELOCITY = 4.5

var target_velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	#var direction = Vector3.ZERO
#
	## We check for each move input and update the direction accordingly.
	#if Input.is_action_pressed("move_right"):
		#direction.x += 1
	#if Input.is_action_pressed("move_left"):
		#direction.x -= 1
	#if Input.is_action_pressed("move_back"):
		## Notice how we are working with the vector's x and z axes.
		## In 3D, the XZ plane is the ground plane.
		#direction.z += 1
	#if Input.is_action_pressed("move_forward"):
		#direction.z -= 1
#
	#if direction != Vector3.ZERO:
		#direction = direction.normalized()
		## Setting the basis property will affect the rotation of the node.
		#$Pivot.basis = Basis.looking_at(direction)

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

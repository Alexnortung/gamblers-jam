extends Item

@onready var light: Light3D = $LightSource
@onready var animation_player: AnimationPlayer = $AnimationPlayer

@export var charge := 0.0
@export var crank_charge := 2.0 # how much one crank rotation gives in charge
@export var max_charge := 20.0
@export var max_possible_charge := 11.0
@export var discharge_rate := 1.0 # Charge per second
@export var crank_penalty_time := 0.3

func use_other_hand() -> void:
	if animation_player.is_playing():
		# Cranked too fast. The rest of the turn takes longer as punishment
		var remaining := animation_player.current_animation_length - animation_player.current_animation_position
		var remaining_real_time := remaining / animation_player.speed_scale
		animation_player.speed_scale = maxf(remaining / (remaining_real_time + crank_penalty_time), 0.05)
		return
	animation_player.speed_scale = 1.0 # reset scale, so they are not punished forever
	# Use on the flashlight, means cranking it.
	charge = clampf(charge + crank_charge, 0.0, max_possible_charge)
	animation_player.play("crank")

func _process(delta: float) -> void:
	charge = clampf(charge - discharge_rate * delta, 0, max_charge)
	light.light_energy = charge / max_charge

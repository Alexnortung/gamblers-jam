extends Item

@onready var light: Light3D = $LightSource

@export var charge = 0
@export var max_charge = 50
@export var discharge_rate = 0.1 # Charge per second

func use_other_hand() -> void:
	# Use on the flashlight, means cranking it.
	charge = clampf(charge + 2, 0, max_charge)

func _process(delta: float) -> void:
	charge = clampf(charge - discharge_rate * delta, 0, max_charge)
	light.light_energy = charge / max_charge

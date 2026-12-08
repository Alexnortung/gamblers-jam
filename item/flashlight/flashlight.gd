extends Item

@onready var light: Light3D = $LightSource
@onready var animation_player: AnimationPlayer = $AnimationPlayer

@export var charge := 0.0
@export var crank_charge := 2.0 # how much one crank rotation gives in charge
@export var max_charge := 20.0
@export var max_possible_charge := 11.0
@export var discharge_rate := 1.0 # Charge per second

@export var crank_jam_time := 0.3
@export var crank_jam_shake_degrees := 6.0 # How far it rattles back and forth
@export var crank_jam_shake_count := 4

@onready var handle := $FlashlightModel/Flashlight/Flashlight_Handle

var is_jammed := false
var jam_angle: float = 0.0 # The angle the handle stopped at, so the crank can resume from there
var jam_tween: Tween = null

func use_other_hand() -> void:
	if is_jammed or animation_player.is_playing():
		jam()
		return
	# Use on the flashlight, means cranking it.
	charge = clampf(charge + crank_charge, 0.0, max_possible_charge)
	animation_player.play("crank")

func jam() -> void:
	if not is_jammed:
		is_jammed = true
		jam_angle = handle.rotation.x
		animation_player.pause()
	# Clicking while jammed restarts the shake, so spamming keeps it stuck
	if jam_tween:
		jam_tween.kill()
		handle.rotation.x = jam_angle

	var step_time := crank_jam_time / (crank_jam_shake_count * 2 + 1)
	var shake := deg_to_rad(crank_jam_shake_degrees)
	jam_tween = create_tween()
	for i in crank_jam_shake_count:
		jam_tween.tween_property(handle, "rotation:x", jam_angle + shake, step_time)
		jam_tween.tween_property(handle, "rotation:x", jam_angle - shake, step_time)
	jam_tween.tween_property(handle, "rotation:x", jam_angle, step_time)
	jam_tween.tween_callback(unjam)

func unjam():
	is_jammed = false
	animation_player.play()

func _process(delta: float) -> void:
	charge = clampf(charge - discharge_rate * delta, 0, max_charge)
	light.light_energy = charge / max_charge

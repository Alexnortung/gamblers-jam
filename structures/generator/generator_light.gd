class_name PoweredLight
extends Node

@export var fade_duration := 2.0
@export var delay := 0.0
@export var flicker_duration := 1.5
## Lowest brightness a flicker can drop to (0–1)
@export var min_flicker := 0.1

@onready var _light := get_parent() as Light3D
var _target_energy: float
var _power := 0.0
var _flicker_value := 1.0
var _flicker_timer := 0.0
var _flicker_time_left := 0.0

func _ready() -> void:
	_target_energy = _light.light_energy
	_light.light_energy = 0.0
	_light.visible = false
	set_process(false)

func power_on() -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_start)
	tween.tween_property(self, "_power", 1.0, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _start() -> void:
	_light.visible = true
	_flicker_time_left = flicker_duration
	set_process(true)

func _process(delta: float) -> void:
	if _flicker_time_left > 0.0:
		_flicker_time_left -= delta
		_flicker_timer -= delta
	if _flicker_timer <= 0.0:
		_flicker_timer = randf_range(0.04, 0.14)
		_flicker_value = randf_range(min_flicker, 1.0)
	else:
		_flicker_value = lerpf(_flicker_value, 1.0, minf(1.0, 12.0 * delta))
	if _power >= 1.0 and absf(_flicker_value - 1.0) < 0.01:
		_light.light_energy = _target_energy
		set_process(false)
		return

	_light.light_energy = _target_energy * _power * _flicker_value


func _on_generator_activated() -> void:
	power_on()

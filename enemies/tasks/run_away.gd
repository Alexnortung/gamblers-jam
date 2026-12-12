@tool
extends EnemyAction
## Runs away from the player.

@export var speed := 4.5
@export var distance := 12.0
@export var max_time := 3.0

var _target: Vector3
var _time := 0.0

func _generate_name() -> String:
	return "RunAway  %.0fm" % distance

func _enter() -> void:
	_target = flee_point(distance)
	_time = 0.0

func _tick(delta: float) -> Status:
	_time += delta
	if move_to(_target, speed) or _time >= max_time:
		return SUCCESS
	return RUNNING

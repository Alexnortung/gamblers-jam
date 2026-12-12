@tool
extends EnemyAction
## Moves to a point behind the player, out of their view.

@export var speed := 3.0
@export var distance_behind := 4.0

var _target: Vector3

func _generate_name() -> String:
	return "SneakBehindPlayer  %.1fm" % distance_behind

func _enter() -> void:
	# The camera looks along -Z, so +Z is behind the player
	_target = closest_nav_point(player.global_position + player.global_basis.z * distance_behind)

func _tick(_delta: float) -> Status:
	return SUCCESS if move_to(_target, speed) else RUNNING

@tool
extends EnemyAction
## Fake charge: rush at the player, then stop short.
## Play a sound before it in the tree, e.g. with BTCallMethod.

@export var speed := 6.0
@export var stop_distance := 2.2
@export var max_time := 0.7

var _time := 0.0

func _generate_name() -> String:
	return "Lunge  stop at %.1fm" % stop_distance

func _enter() -> void:
	_time = 0.0

func _tick(delta: float) -> Status:
	_time += delta
	if player_distance() <= stop_distance or _time >= max_time:
		body.velocity = Vector3.ZERO
		face_player()
		return SUCCESS
	move_to(player.global_position, speed)
	return RUNNING

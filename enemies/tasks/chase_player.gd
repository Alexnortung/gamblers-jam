@tool
extends EnemyAction
## Runs straight at the player. Succeeds once close enough to catch them.

## The player walks at 2.5, so this is faster than they can run away
@export var speed := 3.4
@export var catch_distance := 1.4

func _generate_name() -> String:
	return "ChasePlayer  catch at %.1fm" % catch_distance

func _tick(_delta: float) -> Status:
	if player_distance() <= catch_distance:
		return SUCCESS
	move_to(player.global_position, speed)
	return RUNNING

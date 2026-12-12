@tool
extends EnemyAction
## Succeeds if the player is within range, fails otherwise.

@export var distance := 12.0

func _generate_name() -> String:
	return "PlayerWithin  %.1fm" % distance

func _tick(_delta: float) -> Status:
	return SUCCESS if player_distance() <= distance else FAILURE

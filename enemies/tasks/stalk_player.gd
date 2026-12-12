@tool
extends EnemyAction
## Follows the player but keeps some distance, watching them. Never finishes.

@export var speed := 1.4
@export var keep_distance := 7.0
## Backs off (still facing the player) when closer than this
@export var too_close := 4.0

func _generate_name() -> String:
	return "StalkPlayer  keep %.1fm" % keep_distance

func _tick(_delta: float) -> Status:
	var dist := player_distance()
	if dist > keep_distance:
		move_to(player.global_position, speed)
		return RUNNING
	if dist < too_close:
		move_to(flee_point(keep_distance - dist), speed)
	face_player()
	return RUNNING

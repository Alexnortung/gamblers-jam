@tool
class_name EnemyAction
extends BTAction
## Base for enemy tasks. Works with any CharacterBody3D agent that has a
## NavigationAgent3D child, and targets the first node in the "player" group.

var body: CharacterBody3D
var nav: NavigationAgent3D
var player: Node3D

# Called once when the tree is created for an agent
func _setup() -> void:
	body = agent as CharacterBody3D
	nav = agent.get_node("NavigationAgent3D")
	player = agent.get_tree().get_first_node_in_group("player")

func player_distance() -> float:
	return body.global_position.distance_to(player.global_position)

## Walks along the navmesh towards target. Returns true once arrived
func move_to(target: Vector3, speed: float) -> bool:
	nav.target_position = target
	if nav.is_navigation_finished():
		body.velocity = Vector3.ZERO
		return true
	var dir := nav.get_next_path_position() - body.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return false
	body.velocity = dir.normalized() * speed
	body.move_and_slide()
	body.look_at(body.global_position + dir)
	return false

func face_player() -> void:
	var target := Vector3(player.global_position.x, body.global_position.y, player.global_position.z)
	if body.global_position.distance_squared_to(target) > 0.01:
		body.look_at(target)

func closest_nav_point(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(body.get_world_3d().navigation_map, point)

## Point on the navmesh about `distance` away that is furthest from the player
func flee_point(distance: float) -> Vector3:
	var away := body.global_position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
	var best := body.global_position
	var best_distance := -1.0
	for i in 8:
		var point := closest_nav_point(body.global_position + away.rotated(Vector3.UP, i * TAU / 8.0) * distance)
		var d := point.distance_to(player.global_position)
		if d > best_distance:
			best_distance = d
			best = point
	return best

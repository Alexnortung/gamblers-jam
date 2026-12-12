extends Area3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	print_debug("body entered exit", body)
	if body.is_in_group("player"):
		print_debug("body is player", body)
		Events.player_reached_exit.emit(body)

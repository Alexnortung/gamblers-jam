class_name EscapeWithItemsTask
extends Task

@export var required_item_groups : Array[StringName] = []

func _init():
	# Set a new default for description
	_description = "Escape with required items"

func _on_activated() -> void:
	Events.player_reached_exit.connect(_on_player_reached_exit)

func _on_deactivated() -> void:
	Events.player_reached_exit.disconnect(_on_player_reached_exit)

func _on_player_reached_exit(player: Player) -> void:
	var items := player.get_all_items()
	for group in required_item_groups:
		var is_group_satisfied := items.any(func(item: Item): item.is_in_group(group))
		if not is_group_satisfied:
			return
	# TODO: but can only be completed if you have done all the other tasks
	complete()

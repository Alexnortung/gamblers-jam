class_name PickupTask
extends Task

@export var item_group: StringName

func _on_activated() -> void:
	Events.item_picked_up.connect(_on_item_picked_up)

func _on_deactivated() -> void:
	Events.item_picked_up.disconnect(_on_item_picked_up)

func _on_item_picked_up(item: Item) -> void:
	if item.is_in_group(item_group):
		complete()

class_name ItemReceiver
extends Node

signal item_received(item: Item)

## Items in this group are accepted, e.g. "fuel" or "key_basement"
@export var accepted_group: StringName
@export var prompt := "[Click] Use"
@export var missing_item_prompt := ""
@export var enabled := true

func accepts(item: Item) -> bool:
	return enabled and item != null and item.is_in_group(accepted_group)

func receive(item: Item) -> void:
	item_received.emit(item)

static func find_on(node: Node) -> ItemReceiver:
	for child in node.get_children():
		if child is ItemReceiver:
			return child
	return null

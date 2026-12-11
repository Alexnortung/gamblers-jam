class_name ItemReceiver
extends Node

signal item_received(item: Item)

## Items in this group are accepted, e.g. "fuel" or "key_basement"
@export var accepted_group: StringName = &"fuel"
@export var prompt := "[Click] Use"
@export var missing_item_prompt := ""
@export var enabled := true
@export var totalFuel := 1

var acceptedFuel := 0

func accepts(item: Item) -> bool:
	return enabled and acceptedFuel < totalFuel and item != null and item.is_in_group(accepted_group)

func receive(item: Item) -> void:
	if not accepts(item):
		return
	acceptedFuel += 1
	if acceptedFuel >= totalFuel:
		enabled = false
	item_received.emit(item)

static func find_on(node: Node) -> ItemReceiver:
	for child in node.get_children():
		if child is ItemReceiver:
			return child
	return null

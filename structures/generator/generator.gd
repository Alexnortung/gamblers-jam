extends StaticBody3D

signal activated()

@export var _activated := false
@onready var item_receiver := $ItemReceiver

func _ready():
	if _activated:
		item_receiver.enabled = false
	else:
		item_receiver.item_received.connect(_on_item_received)

func _on_item_received(item: Item):
	if item.get_parent():
		item.get_parent().remove_child(item)
	item.queue_free()
	if item_receiver.acceptedFuel >= item_receiver.totalFuel:
		activate()

func activate():
	if _activated:
		return
	_activated = true
	item_receiver.enabled = false
	activated.emit()

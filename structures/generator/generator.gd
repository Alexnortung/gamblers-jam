extends StaticBody3D

signal activated()

@export var _activated := false
@onready var item_receiver := $ItemReceiver

func _ready():
	item_receiver.item_received.connect(_on_item_received)

func _on_item_received(item: Item):
	# consume fuel
	item.queue_free()
	activate()

func activate():
	_activated = true
	item_receiver.enabled = false
	activated.emit()
	Events.generator_fueled.emit()

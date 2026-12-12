extends StaticBody3D

signal activated()

@export var _activated := false
@onready var item_receiver := $ItemReceiver
@onready var generator_audio: AudioStreamPlayer3D = $GeneratorAudio
@onready var after_power_audio: AudioStreamPlayer3D = $AfterPowerAudio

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
	if generator_audio:
		generator_audio.play()
	if after_power_audio:
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(after_power_audio):
				after_power_audio.play()
		)
	activated.emit()

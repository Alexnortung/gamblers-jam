class_name FuelGeneratorTask
extends Task

func _on_activated() -> void:
	Events.generator_fueled.connect(complete)

func _on_deactivated() -> void:
	Events.generator_fueled.disconnect(complete)

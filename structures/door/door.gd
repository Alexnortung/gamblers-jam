class_name Door
extends BaseDoor

@export var doorHandle1 : MeshInstance3D
@export var doorHandle2 : MeshInstance3D

func _process(delta: float) -> void:
	super._process(delta)
	var handleTarget := deg_to_rad(-25.0) if isDragging else 0.0
	var step := minf(1.0, smoothSpeed * delta)
	if doorHandle1:
		doorHandle1.rotation.y = lerpf(doorHandle1.rotation.y, handleTarget, step)
	if doorHandle2:
		doorHandle2.rotation.y = lerpf(doorHandle2.rotation.y, handleTarget, step)

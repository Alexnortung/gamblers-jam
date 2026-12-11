class_name Door
extends Node3D

@export var mainDoor : MeshInstance3D
@export var doorHandle1 : MeshInstance3D
@export var doorHandle2 : MeshInstance3D

@export var doorRestPos : float = 0.0
@export var doorMaxTurn: float = -108.0
@export var dragSensitivity : float = 0.35
@export var smoothSpeed : float = 10.0
@export var locked := false
@export var lock_prompt := ""

@export var key_id := "" 


var currentAngle : float = 0.0
var targetAngle : float = 0.0
var isDragging : bool = false
var baseBasis : Basis

func _ready() -> void:
	currentAngle = doorRestPos
	targetAngle = doorRestPos
	if mainDoor:
		baseBasis = mainDoor.transform.basis

func _process(delta: float) -> void:
	if not mainDoor:
		return
	var step := minf(1.0, smoothSpeed * delta)
	currentAngle = lerpf(currentAngle, targetAngle, step)
	mainDoor.transform.basis = Basis(Vector3.UP, deg_to_rad(currentAngle)) * baseBasis
	var handleTarget := deg_to_rad(-25.0) if isDragging else 0.0
	if doorHandle1:
		doorHandle1.rotation.y = lerpf(doorHandle1.rotation.y, handleTarget, step)
	if doorHandle2:
		doorHandle2.rotation.y = lerpf(doorHandle2.rotation.y, handleTarget, step)

func start_drag() -> void:
	isDragging = true

func drag(delta_x: float) -> void:
	var min_ang := minf(doorRestPos, doorMaxTurn)
	var max_ang := maxf(doorRestPos, doorMaxTurn)
	targetAngle = clampf(targetAngle + delta_x * dragSensitivity, min_ang, max_ang)

func stop_drag() -> void:
	isDragging = false
	
func unlock():
	locked = false

static func find_from(node: Node) -> Door:
	while node:
		if node is Door:
			return node
		node = node.get_parent()
	return null

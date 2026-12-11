extends Node

signal changed

@export var tasks: Array[Task] = []

var _updating := false

func _ready() -> void:
	for task in tasks:
		task.changed.connect(_on_task_changed)
	start_run()

## Call before (re)loading the level
func start_run() -> void:
	for task in tasks:
		task.start_run()
	_on_task_changed()

func active_tasks() -> Array[Task]:
	return tasks.filter(func(t: Task): return t.is_active())

func _on_task_changed() -> void:
	if _updating:
		return
	_updating = true
	for task in tasks:
		task.update_active()
	_updating = false
	changed.emit()

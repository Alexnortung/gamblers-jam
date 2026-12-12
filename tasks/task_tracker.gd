extends Control

@onready var list_container = $VBoxContainer
@export var task_manager: TaskManager

func add_task(text: String):
	var label := _create_task_node(text)
	list_container.add_child(label)

func _create_task_node(text: String) -> Label:
	var label = Label.new()
	label.text = text
	return label

func _ready() -> void:
	if not task_manager:
		task_manager = (owner as Player).task_manager
	if task_manager:
		task_manager.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	for child in list_container.get_children():
		child.queue_free()
	if not task_manager:
		return
	for task in task_manager.active_tasks():
		add_task(task.get_description())

extends Control

@onready var list_container = $VBoxContainer

func add_task(text: String):
	var label := _create_task_node(text)
	list_container.add_child(label)

func _create_task_node(text: String) -> Label:
	var label = Label.new()
	label.text = text
	return label

func _ready() -> void:
	Tasks.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	for child in list_container.get_children():
		child.queue_free()
	for task in Tasks.active_tasks():
		add_task(task.get_description())

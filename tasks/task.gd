class_name Task
extends Resource

signal completed

@export var _description: String = ""
## Tasks that must be completed before this one becomes active
@export var requires: Array[Task] = []

var _completed := false
var _is_active := false

## This function can be overloaded if you want to change a count for example
func get_description() -> String:
	return _description

func is_completed() -> bool:
	return _completed

func is_active() -> bool:
	return _is_active

## Called by the manager at the start of every run
func start_run() -> void:
	_set_active(false)
	_completed = false
	_reset()
	emit_changed()

## Called by the manager whenever any task changes
func update_active() -> void:
	_set_active(not _completed and requires.all(func(t: Task): return t.is_completed()))

func complete() -> void:
	if _completed or not _is_active:
		return
	_completed = true
	_set_active(false)
	completed.emit()
	emit_changed()

func _set_active(value: bool) -> void:
	if value == _is_active:
		return
	_is_active = value
	if value:
		_on_activated()
	else:
		_on_deactivated()
	emit_changed()

# Override these in subclasses

## Reset any progress, e.g. counters
func _reset() -> void:
	pass

## Start listening for whatever completes this task
func _on_activated() -> void:
	pass

## Stop listening
func _on_deactivated() -> void:
	pass

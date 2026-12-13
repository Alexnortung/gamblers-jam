extends Control

@onready var label: Label = $Label
@onready var typewriter: AudioStreamPlayer = $Typewriter
@onready var space_button: Sprite2D = $SpaceButton
@onready var controls: ColorRect = $controls

const GAME_SCENE := "res://main_game.scn"
var _is_starting: bool = false

var dialogue : Array = [
	"You are here to retrieve a document!",
	"But why?",
	"We don't need that document anyway!",
	"Are you making an excuse again?",
	"To play GTA 6?",
	"We all know that place has been abandoned",
	"for almost a decade.",
	"....",
	"uh."
]

var idx := 0
var is_printing := false
var controls_panel_open := false

func _ready() -> void:
	controls_panel_open = false
	controls.visible = false
	ResourceLoader.load_threaded_request(GAME_SCENE)
	printText()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_accept"):
		return

	if is_printing:
		return

	if controls_panel_open:
		if _is_starting:
			return
		_is_starting = true
		get_viewport().set_input_as_handled()
		controls.visible = false
		label.text = "Loading..."
		await get_tree().process_frame
		get_tree().change_scene_to_file(GAME_SCENE)
	else:
		get_viewport().set_input_as_handled()
		idx += 1
		printText()

func printText() -> void:
	if idx >= dialogue.size():
		controls.visible = true
		controls_panel_open = true
		space_button.visible = false
		return

	space_button.visible = false
	is_printing = true
	label.text = ""
	for char_ in dialogue[idx]:
		if not is_inside_tree():
			return
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree():
			return
		typewriter.play()
		label.text += char_
	is_printing = false
	space_button.visible = true

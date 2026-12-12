extends Control

@onready var label: Label = $Label
@onready var typewriter: AudioStreamPlayer = $Typewriter
@onready var space_button: Sprite2D = $SpaceButton
@onready var controls: ColorRect = $controls

const GAME_SCENE := "res://main_game.scn"
var _is_starting: bool = false

var dialogue : Array = [
	"You are here to retrieve a document!",
	#"But why?",
	#"We don't need that document anyway!",
	#"Are you making an excuse again?",
	#"To play GTA 6?",
	#"We all know that place has been abandoned",
	#"for almost a decade.",
	#"....",
	#"uh."
]

var idx := 0
var is_printing := false

func _ready() -> void:
	controls.visible = false;
	printText()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if is_printing:
			return
		idx += 1;
		printText()
		
	if event.is_action_pressed("ui_accept") and controls.visible == true and not _is_starting:
		ResourceLoader.load_threaded_request(GAME_SCENE)
	
		await get_tree().create_timer(2.0).timeout
		
		while ResourceLoader.load_threaded_get_status(GAME_SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		
		var scene: PackedScene = ResourceLoader.load_threaded_get(GAME_SCENE)
		get_tree().change_scene_to_packed(scene)

func printText() -> void:
	if idx >= dialogue.size():
			controls.visible = true;
			return
	space_button.visible = false;
	is_printing = true;
	label.text = ""
	for char_ in dialogue[idx]:
		await get_tree().create_timer(0.1).timeout
		typewriter.play()
		label.text += char_
	is_printing = false;
	space_button.visible = true;

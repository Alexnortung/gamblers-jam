extends Node2D

var button_type = null



func _on_start_pressed() -> void:
	button_type = "start"
	$fader.show()
	$fader/Fade_Timer.start()
	$fader/AnimationPlayer.play("fade_in")


func _on_option_pressed() -> void:
	button_type = "option"
	$fader.show()
	$fader/Fade_Timer.start()
	$fader/AnimationPlayer.play("fade_in")


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_fade_timer_timeout():
	if button_type == "start":
		get_tree().change_scene_to_file("res://option.tscn/Game.tscn")
		
	elif button_type == "option":
		get_tree().change_scene_to_file("res://option.tscn/option.tscn")

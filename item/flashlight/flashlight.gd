extends Item

@onready var light: Light3D = $LightSource
@onready var spill_light: SpotLight3D = $SpillLight
@onready var beam_cone: MeshInstance3D = $BeamCone
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var crank_audio: AudioStreamPlayer3D = $CrankAudio

@export var charge := 25.0
@export var crank_duration := 5.5
@export var max_charge := 25.0
@export var max_possible_charge := 25.0
@export var discharge_rate := 1.0 # Charge per second
@export var max_light_energy := 2.8
@export var low_charge_threshold := 0.25

@export var crank_jam_time := 0.3
@export var crank_jam_shake_degrees := 6.0 # How far it rattles back and forth
@export var crank_jam_shake_count := 4

@onready var handle := $FlashlightModel/Flashlight/Flashlight_Handle

var is_jammed := false
var is_cranking := false
var crank_time: float = 0.0
var jam_angle: float = 0.0 # The angle the handle stopped at, so the crank can resume from there
var jam_tween: Tween = null
var flicker_value: float = 1.0
var flicker_timer: float = 0.0
var beam_material: ShaderMaterial = null
var ghost: Node = null

func _ready() -> void:
	super()
	ghost = get_tree().get_first_node_in_group("ghost")
	if beam_cone and beam_cone.mesh:
		beam_material = beam_cone.mesh.surface_get_material(0) as ShaderMaterial

func use_other_hand() -> void:
	if is_jammed or is_cranking:
		jam()
		return
	# Use on the flashlight, means cranking it.
	is_cranking = true
	crank_time = 0.0
	animation_player.play("crank")
	if crank_audio:
		crank_audio.play()

func jam() -> void:
	if not is_jammed:
		is_jammed = true
		jam_angle = handle.rotation.x
		animation_player.pause()
		if crank_audio and crank_audio.playing:
			crank_audio.stop()
	# Clicking while jammed restarts the shake, so spamming keeps it stuck
	if jam_tween:
		jam_tween.kill()
		handle.rotation.x = jam_angle

	var step_time := crank_jam_time / (crank_jam_shake_count * 2 + 1)
	var shake := deg_to_rad(crank_jam_shake_degrees)
	jam_tween = create_tween()
	for i in crank_jam_shake_count:
		jam_tween.tween_property(handle, "rotation:x", jam_angle + shake, step_time)
		jam_tween.tween_property(handle, "rotation:x", jam_angle - shake, step_time)
	jam_tween.tween_property(handle, "rotation:x", jam_angle, step_time)
	jam_tween.tween_callback(unjam)

func unjam():
	is_jammed = false
	animation_player.play()
	if crank_audio:
		crank_audio.play(crank_time)

func _process(delta: float) -> void:
	if is_cranking:
		if not is_jammed:
			crank_time += delta
			charge = clampf(charge + (max_possible_charge / crank_duration) * delta, 0.0, max_possible_charge)
			if not animation_player.is_playing() or crank_time >= crank_duration:
				is_cranking = false
				if crank_audio:
					crank_audio.stop()
	else:
		charge = clampf(charge - discharge_rate * delta, 0.0, max_charge)

	var ratio := charge / max_charge
	var curve := pow(ratio, 0.65)
	var interference := float(ghost.get("interference")) if ghost else 0.0
	if is_jammed:
		flicker_value = 0.3
	elif is_cranking:
		if ratio < 0.2:
			flicker_timer -= delta
			if flicker_timer <= 0.0:
				flicker_timer = randf_range(0.05, 0.14)
				flicker_value = randf_range(0.2, 0.9)
		else:
			flicker_value = 0.82 + 0.18 * sin(crank_time * TAU * 1.1)
	elif interference > 0.2:
		flicker_timer -= delta
		if flicker_timer <= 0.0:
			flicker_timer = randf_range(0.03, 0.11)
			flicker_value = randf_range(0.15, 1.0)
	elif ratio > 0.0 and ratio < low_charge_threshold:
		flicker_timer -= delta
		if flicker_timer <= 0.0:
			flicker_timer = randf_range(0.04, 0.14)
			flicker_value = randf_range(0.25, 1.0)
	else:
		flicker_value = lerpf(flicker_value, 1.0, minf(1.0, 12.0 * delta))

	var power := curve * flicker_value
	light.light_energy = power * max_light_energy
	spill_light.light_energy = power * max_light_energy * 0.25
	var warm := clampf((low_charge_threshold - ratio) / low_charge_threshold, 0.0, 1.0)
	light.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.72, 0.45), warm)
	if beam_cone:
		beam_cone.visible = power > 0.01
	if beam_material:
		beam_material.set_shader_parameter("beam_strength", power)

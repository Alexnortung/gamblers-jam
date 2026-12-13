extends Node3D
@export var Gitems_need_spawning: Array[PackedScene] = []
@export var Fitems_need_spawning: Array[PackedScene] = []
@export var Ditems_need_spawning: Array[PackedScene] = []
#Reference of the nodes holding the marker3D's
#G=Generator, F=Fuel, D=Document
@onready var Gspawn_container: Node3D = $GeneratorSpawns
@onready var Fspawn_container: Node3D = $FuelSpawns
@onready var Dspawn_container: Node3D = $DocumentSpawns


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Grandom_spawn()
	Frandom_spawn()
	Drandom_spawn()

	
#Item spawn function
func Grandom_spawn() -> void:
	#Pull "Marker3D" from spawnpoint parrents
	var Gspawn: Array[Node] = Gspawn_container.get_children()
	#Verify available spawns
	if Gspawn.size() < Gitems_need_spawning.size():
		push_warning("There isn't enough spawnpoints for all items!")
		return
	#Randomize the spawns
	Gspawn.shuffle()
	for i in range(Gitems_need_spawning.size()):
		var Gitem_scene: PackedScene = Gitems_need_spawning[i]
		if Gitem_scene == null:
			continue
		
		var Gchoose_new: Node3D = Gitem_scene.instantiate()
		var Gchosen_spawn: Node3D = Gspawn[i]
		
		#spawn in the item
		add_child(Gchoose_new)
		Gchoose_new.global_transform = Gchosen_spawn.global_transform
		
		
	
func Frandom_spawn() -> void:
	#Pull "Marker3D" from spawnpoint parrents
	var Fspawn: Array[Node] = Fspawn_container.get_children()
	#Verify available spawns
	if Fspawn.size() < Fitems_need_spawning.size():
		push_warning("There isn't enough spawnpoints for all items!")
		return
	#Randomize the spawns
	Fspawn.shuffle()
	for i in range(Fitems_need_spawning.size()):
		var Fitem_scene: PackedScene = Fitems_need_spawning[i]
		if Fitem_scene == null:
			continue
		
		var Fchoose_new: Node3D = Fitem_scene.instantiate()
		var Fchosen_spawn: Node3D = Fspawn[i]
		
		#spawn in the item
		add_child(Fchoose_new)
		Fchoose_new.global_transform = Fchosen_spawn.global_transform

func Drandom_spawn() -> void:
	#Pull "Marker3D" from spawnpoint parrents
	var Dspawn: Array[Node] = Dspawn_container.get_children()
	#Verify available spawns
	if Dspawn.size() < Ditems_need_spawning.size():
		push_warning("There isn't enough spawnpoints for all items!")
		return
	#Randomize the spawns
	Dspawn.shuffle()
	for i in range(Ditems_need_spawning.size()):
		var Ditem_scene: PackedScene = Ditems_need_spawning[i]
		if Ditem_scene == null:
			continue
		
		var Dchoose_new: Node3D = Ditem_scene.instantiate()
		var Dchosen_spawn: Node3D = Dspawn[i]
		
		#spawn in the item
		add_child(Dchoose_new)
		Dchoose_new.global_transform = Dchosen_spawn.global_transform
	
	

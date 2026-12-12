extends Item


func _ready():
	set_default_collision()

func set_default_collision():
	self.set_collision_layer_value(3, true)
	self.set_collision_mask_value(1, true)
	self.set_collision_mask_value(3, true)

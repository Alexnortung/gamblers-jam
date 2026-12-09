# Abstract class for an item. Every item in the game should extend this class
class_name Item
extends RigidBody3D

var data: ItemData
var move_tween: Tween

func _ready():
	set_default_collision()

func set_default_collision():
	self.set_collision_layer_value(3, true)
	self.set_collision_mask_value(1, true)
	self.set_collision_mask_value(3, true)

# Use the item with the hand that is holding the item
func use() -> void:
	# TODO: we could add signals, so each concrete item could emit a signal when used.
	# That way we do not need to use the player (or something else) in the parameters of this function.
	pass

# If the player has another hand available, this function should be called.
# You can override this function in an item to make sure it can only be used if the player has a second hand available.
# Such as cranking the handle on the flashlight.
func use_other_hand() -> void:
	use()

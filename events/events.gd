extends Node
@warning_ignore_start("unused_signal")

signal item_picked_up(item: Item)
signal item_dropped(item: Item)
signal generator_fueled
signal document_collected
signal player_reached_exit(player: Player)
## Called once all tasks are done and the escape task completed
signal escaped

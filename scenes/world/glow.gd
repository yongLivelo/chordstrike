extends WorldEnvironment
## The glow around everything bright. It is by far the most expensive effect, so only the highest graphics level has it.

@onready var glow: Environment = environment


func _ready() -> void:
	apply_graphics()


func apply_graphics() -> void:
	var level: int = Settings.get_value("graphics")
	environment = glow if level >= Settings.graphics_level.HIGH else null
	get_viewport().use_hdr_2d = level > Settings.graphics_level.LOW

@tool
extends "res://scripts/box_body.gd"

# A platform that shuttles between its placed position and `travel` away from
# it, pausing at each end. Goes on an AnimatableBody3D so it carries the player.

@export var travel := Vector3(0.0, 0.0, -4.0)
@export var travel_time := 3.0
@export var pause_time := 1.0

var _origin := Vector3.ZERO
var _time := 0.0

func _ready() -> void:
	super()
	_origin = position
	# Stay put while being placed in the editor.
	set_physics_process(not Engine.is_editor_hint())

func _physics_process(delta: float) -> void:
	var leg_time := pause_time + travel_time
	_time = fmod(_time + delta, leg_time * 2.0)

	var progress := smoothstep(0.0, 1.0, (fmod(_time, leg_time) - pause_time) / travel_time)
	if _time >= leg_time:
		progress = 1.0 - progress
	position = _origin + travel * progress

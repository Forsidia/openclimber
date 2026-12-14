@tool
extends "res://scripts/box_body.gd"

# A platform that shakes once the player stands on it, drops away, and comes
# back a few seconds later. Only the mesh moves; the body just stops colliding.

enum State { SOLID, SHAKING, GONE }

const FALL_TIME := 0.8
const FALL_ACCELERATION := 25.0
const SHAKE_AMOUNT := 0.04
# How far above the top surface the player's feet are looked for.
const SENSOR_HEIGHT := 0.2

@export var shake_time := 0.8
@export var return_time := 3.0

var _state := State.SOLID
var _time := 0.0
var _sensor: Area3D

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return

	var shape := BoxShape3D.new()
	shape.size = size + Vector3.UP * SENSOR_HEIGHT
	var sensor_collision := CollisionShape3D.new()
	sensor_collision.shape = shape
	_sensor = Area3D.new()
	_sensor.position = Vector3.UP * SENSOR_HEIGHT * 0.5
	_sensor.add_child(sensor_collision)
	add_child(_sensor)

func _physics_process(delta: float) -> void:
	_time += delta
	match _state:
		State.SOLID:
			var player := _touching_player()
			if player != null and player.is_on_floor():
				_enter(State.SHAKING)
		State.SHAKING:
			_mesh.position = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * SHAKE_AMOUNT
			if _time >= shake_time:
				_collision.disabled = true
				_enter(State.GONE)
		State.GONE:
			_mesh.position = Vector3.DOWN * 0.5 * FALL_ACCELERATION * _time * _time
			_mesh.visible = _time < FALL_TIME
			# Never reappear around the player.
			if _time >= return_time and _touching_player() == null:
				_collision.disabled = false
				_mesh.position = Vector3.ZERO
				_mesh.visible = true
				_enter(State.SOLID)

func _enter(state: State) -> void:
	_state = state
	_time = 0.0

func _touching_player() -> CharacterBody3D:
	for body in _sensor.get_overlapping_bodies():
		if body is CharacterBody3D:
			return body
	return null

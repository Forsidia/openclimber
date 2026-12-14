@tool
extends Node3D

# A rope hanging from this node, drawn as a chain of short cylinders in one
# MultiMesh. While held it is a straight line from the anchor to the climber's
# feet with a loose tail; let go, it swings freely and then goes to sleep, so a
# rope at rest costs nothing. It has no physics bodies: the player looks for a
# rope in reach with nearest_point().

const SEGMENT_LENGTH := 0.25
const RADIUS := 0.045
const GRAVITY := 19.6
const DAMPING := 0.985
const ITERATIONS := 8
# Asleep once no point has moved further than this per step for a while.
const SLEEP_MOVEMENT := 0.0015
const SLEEP_STEPS := 30
const COLORS: Array[Color] = [Color(0.72, 0.56, 0.34), Color(0.58, 0.43, 0.24)]

@export_range(1.0, 30.0) var length := 6.0:
	set(value):
		length = value
		if is_inside_tree():
			_rebuild()

var _points := PackedVector3Array()
var _previous := PackedVector3Array()
var _segment := SEGMENT_LENGTH
var _held := false
var _hold_point := Vector3.ZERO
var _hold_distance := 0.0
var _still_steps := 0
var _multimesh: MultiMesh

func _ready() -> void:
	add_to_group("rope")
	_rebuild()
	set_physics_process(false)

# The point of the rope closest to `world_point`, as its distance along the
# rope (x) and the gap to it (y).
func nearest_point(world_point: Vector3) -> Vector2:
	var local := to_local(world_point)
	var best := Vector2(0.0, INF)
	for index in _points.size():
		var gap := _points[index].distance_to(local)
		if gap < best.y:
			best = Vector2(index * _segment, gap)
	return best

# Pulls the rope straight from the anchor through `world_point`, taut for
# `distance` along its length. Called every step while someone is on it.
func hold(world_point: Vector3, distance: float) -> void:
	_held = true
	_hold_distance = minf(distance, length)
	_hold_point = to_local(world_point).normalized() * _hold_distance
	_still_steps = 0
	set_physics_process(true)

func release() -> void:
	_held = false

func _physics_process(delta: float) -> void:
	var last := _points.size() - 1
	# Points up to here are placed directly; the rest are simulated.
	var fixed := mini(int(_hold_distance / _segment), last) if _held else 0
	for index in range(1, fixed + 1):
		_previous[index] = _points[index]
		_points[index] = _hold_point * (index * _segment / _hold_distance)

	var fall := Vector3.DOWN * GRAVITY * delta * delta
	for index in range(fixed + 1, last + 1):
		var point := _points[index]
		_points[index] = point + (point - _previous[index]) * DAMPING + fall
		_previous[index] = point

	for iteration in ITERATIONS:
		for index in range(fixed + 1, last + 1):
			_link(index, fixed, false)
	# A last pass from the top down leaves no stretch.
	for index in range(fixed + 1, last + 1):
		_link(index, fixed, true)

	_draw()
	if not _held:
		_sleep_when_still()

# Restores the distance between a point and the one above it. The first
# simulated point hangs from the held end rather than from a rope point.
func _link(index: int, fixed: int, move_lower_only: bool) -> void:
	var upper := _points[index - 1]
	var rest := _segment
	var pinned := move_lower_only or index == fixed + 1
	if _held and index == fixed + 1:
		upper = _hold_point
		rest = index * _segment - _hold_distance

	var offset := _points[index] - upper
	var distance := offset.length()
	if distance < 0.0001:
		return
	var correction := offset * ((distance - rest) / distance)
	if pinned:
		_points[index] -= correction
	else:
		_points[index] -= correction * 0.5
		_points[index - 1] += correction * 0.5

func _sleep_when_still() -> void:
	for index in _points.size():
		if _points[index].distance_squared_to(_previous[index]) > SLEEP_MOVEMENT * SLEEP_MOVEMENT:
			_still_steps = 0
			return
	_still_steps += 1
	if _still_steps >= SLEEP_STEPS:
		set_physics_process(false)

func _rebuild() -> void:
	var count := maxi(ceili(length / SEGMENT_LENGTH), 1)
	_segment = length / count
	_points.resize(count + 1)
	for index in count + 1:
		_points[index] = Vector3.DOWN * _segment * index
	_previous = _points.duplicate()

	if _multimesh == null:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.95
		var mesh := CylinderMesh.new()
		mesh.top_radius = RADIUS
		mesh.bottom_radius = RADIUS * 1.25
		mesh.radial_segments = 8
		mesh.rings = 0
		mesh.material = material

		_multimesh = MultiMesh.new()
		_multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_multimesh.use_colors = true
		_multimesh.mesh = mesh
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = _multimesh
		add_child(instance)

	# Fixed bounds wherever it swings, so they are not worked out every step.
	_multimesh.custom_aabb = AABB(Vector3.ONE * -length, Vector3.ONE * length * 2.0)
	(_multimesh.mesh as CylinderMesh).height = _segment * 1.1
	_multimesh.instance_count = count
	for index in count:
		_multimesh.set_instance_color(index, COLORS[index % COLORS.size()])
	_draw()

func _draw() -> void:
	for index in _points.size() - 1:
		var upper := _points[index]
		var lower := _points[index + 1]
		var along := upper - lower
		if along.length_squared() < 0.000001:
			continue
		var turn := Basis(Quaternion(Vector3.UP, along.normalized()))
		_multimesh.set_instance_transform(index, Transform3D(turn, (upper + lower) * 0.5))

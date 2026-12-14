extends Node

# Swinging on and climbing ropes. The hands are a pendulum on the taut part of
# the rope: gravity and the player's push act on them, and the body hangs below.

# Where the hands hold the rope and the feet pinch it, in player-local space.
const HAND_HEIGHT := 1.55
const FOOT_HEIGHT := 0.45
const ROPE_OFFSET := 0.42
const GRAB_REACH := 0.7
# The hands never get closer to the anchor than this.
const MIN_GRIP_DISTANCE := 1.2
const GRAVITY := 19.6
const SWING_PUSH := 6.5
# Pushing against the current swing is weaker, so holding one direction builds
# the swing up instead of only leaning on it.
const COUNTER_PUSH := 0.25
const SWING_DAMPING := 0.12
const MAX_SWING_ANGLE := deg_to_rad(65.0)
const CLIMB_SPEED := 2.2
const JUMP_BOOST := 1.15
const JUMP_LIFT := 7.0
const REGRAB_COOLDOWN := 0.5
const TURN_SPEED := 10.0
const SNAP_SPEED := 12.0
# One hand-over-hand cycle covers this much rope; a hand holds still on the
# rope for most of it and reaches for the next hold in the rest.
const STRIDE := 0.5
const HOLD_SHARE := 0.7

var rope: Node3D
var grip_distance := 0.0
var velocity := Vector3.ZERO
var player

var _hands := Vector3.ZERO
# Eases the body onto the rope after a grab from a little way off.
var _snap_offset := Vector3.ZERO
var _last_rope: Node3D
var _cooldown := 0.0

func is_on_rope() -> bool:
	return rope != null

func tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)

func notify_floor() -> void:
	# A dropped rope can be grabbed again after touching the floor.
	if is_inf(_cooldown):
		_cooldown = 0.0

func try_grab() -> bool:
	var reach_point: Vector3 = player.global_position + Vector3.UP * HAND_HEIGHT
	var best_gap := GRAB_REACH
	for candidate: Node3D in get_tree().get_nodes_in_group("rope"):
		if candidate == _last_rope and _cooldown > 0.0:
			continue
		# Skip ropes that are nowhere near without looking at their points.
		if candidate.global_position.distance_to(reach_point) > candidate.length + GRAB_REACH:
			continue
		var nearest: Vector2 = candidate.nearest_point(reach_point)
		if nearest.y < best_gap:
			best_gap = nearest.y
			rope = candidate
			grip_distance = clampf(nearest.x, MIN_GRIP_DISTANCE, candidate.length)
	if rope == null:
		return false

	velocity = player.velocity
	_hands = rope.global_position + _away_from_anchor(reach_point) * grip_distance
	_snap_offset = player.global_position - _body_origin(_hands, player.global_basis.orthonormalized())
	return true

# `push` is the world direction to swing in, `climb` is 1 for up, -1 for down.
func physics_step(delta: float, push: Vector3, climb: float) -> void:
	var anchor := rope.global_position
	grip_distance = clampf(grip_distance - climb * CLIMB_SPEED * delta, MIN_GRIP_DISTANCE, rope.length)

	velocity += Vector3.DOWN * GRAVITY * delta
	if push.length_squared() > 0.0001:
		var strength := SWING_PUSH if velocity.dot(push) >= 0.0 else SWING_PUSH * COUNTER_PUSH
		velocity += push * strength * delta
	velocity *= 1.0 - SWING_DAMPING * delta

	var away := _away_from_anchor(_hands + velocity * delta)
	_hands = anchor + away * grip_distance
	velocity -= away * velocity.dot(away)
	# Never faster than would just carry the swing to its steepest angle.
	var headroom := grip_distance * (-away.y - cos(MAX_SWING_ANGLE))
	velocity = velocity.limit_length(sqrt(maxf(2.0 * GRAVITY * headroom, 0.0)))

	_move_body(delta, away)
	if is_on_rope():
		rope.hold(_hands, grip_distance + HAND_HEIGHT - FOOT_HEIGHT)

func jump_off() -> void:
	var jump_velocity := velocity * JUMP_BOOST
	jump_velocity.y = maxf(jump_velocity.y, 0.0) * 0.5 + JUMP_LIFT
	_let_go(jump_velocity, REGRAB_COOLDOWN)

func drop() -> void:
	_let_go(velocity, INF)

# World-space grips for the rig: left hand, right hand, left foot, right foot.
func get_grips() -> Array[Dictionary]:
	var grips: Array[Dictionary] = []
	var body: Transform3D = player.global_transform
	for index in 4:
		var is_hand := index < 2
		var height := (HAND_HEIGHT if is_hand else FOOT_HEIGHT) + _limb_shift(0.0 if index % 2 == 0 else 0.5)
		grips.append({
			"position": body * Vector3(0.0, height, -ROPE_OFFSET),
			"normal": body.basis.z,
			"attached": is_hand or grip_distance + HAND_HEIGHT - height <= rope.length,
		})
	return grips

# How far a limb is above its resting height, from how much rope has been
# climbed: it slides down past the body while holding, then reaches back up.
func _limb_shift(phase: float) -> float:
	var reach := STRIDE * HOLD_SHARE * 0.5
	var cycle := fposmod(phase - grip_distance / STRIDE, 1.0)
	if cycle < HOLD_SHARE:
		return lerpf(reach, -reach, cycle / HOLD_SHARE)
	return lerpf(-reach, reach, (cycle - HOLD_SHARE) / (1.0 - HOLD_SHARE))

func _move_body(delta: float, away: Vector3) -> void:
	# The body hangs along the rope and turns to face where the camera looks.
	var forward := Basis.from_euler(Vector3(0.0, player.camera_yaw, 0.0)) * Vector3.FORWARD
	var target_basis := Basis.looking_at(forward.slide(away), -away)
	var weight := minf(1.0, delta * TURN_SPEED)
	var basis: Basis = player.global_basis.orthonormalized().slerp(target_basis, weight).orthonormalized()
	player.global_basis = basis

	_snap_offset = _snap_offset.lerp(Vector3.ZERO, 1.0 - exp(-SNAP_SPEED * delta))
	var origin := _body_origin(_hands, basis) + _snap_offset
	var collision: KinematicCollision3D = player.move_and_collide(origin - player.global_position)
	if collision == null:
		return

	var normal := collision.get_normal()
	if normal.y > 0.7:
		# Feet on the ground: step off.
		_let_go(velocity, REGRAB_COOLDOWN)
		return
	# Stopped by a wall: the hands stay with the body and lose that speed.
	_hands += player.global_position - origin
	grip_distance = clampf(rope.global_position.distance_to(_hands), MIN_GRIP_DISTANCE, rope.length)
	if velocity.dot(normal) < 0.0:
		velocity = velocity.slide(normal)

func _body_origin(hands: Vector3, basis: Basis) -> Vector3:
	return hands - basis * Vector3(0.0, HAND_HEIGHT, -ROPE_OFFSET)

func _away_from_anchor(point: Vector3) -> Vector3:
	var away := point - rope.global_position
	return away.normalized() if away.length_squared() > 0.0001 else Vector3.DOWN

func _let_go(new_velocity: Vector3, cooldown: float) -> void:
	rope.release()
	_last_rope = rope
	_cooldown = cooldown
	rope = null
	player.velocity = new_velocity

class_name SpringDamper3D
extends RefCounted

## Reusable second-order spring-damper solver for Vector3 offsets and rotations.
## Integrates F = stiffness * (target - value) - damping * velocity with fixed-cap sub-stepping
## so behavior remains stable and consistent across varying frame rates.

const MAX_SUBSTEP: float = 1.0 / 240.0
const MAX_DELTA: float = 0.1
const REST_EPSILON: float = 0.00001

var stiffness: float = 180.0
var damping: float = 18.0
var value: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO


func _init(p_stiffness: float = 180.0, p_damping: float = 18.0) -> void:
	stiffness = maxf(p_stiffness, 0.0)
	damping = maxf(p_damping, 0.0)


func configure(p_stiffness: float, p_damping: float) -> void:
	stiffness = maxf(p_stiffness, 0.0)
	damping = maxf(p_damping, 0.0)


func add_impulse(impulse: Vector3) -> void:
	velocity += impulse


func add_displacement(offset: Vector3) -> void:
	value += offset


func reset(p_value: Vector3 = Vector3.ZERO) -> void:
	value = p_value
	target = p_value
	velocity = Vector3.ZERO


func step(delta: float) -> Vector3:
	if delta <= 0.0:
		return value

	var dt: float = minf(delta, MAX_DELTA)
	var steps: int = maxi(1, int(ceilf(dt / MAX_SUBSTEP)))
	var sub_dt: float = dt / float(steps)

	for _i in range(steps):
		var accel: Vector3 = (target - value) * stiffness - velocity * damping
		velocity += accel * sub_dt
		value += velocity * sub_dt

	var rest_sq: float = REST_EPSILON * REST_EPSILON
	if (target - value).length_squared() < rest_sq and velocity.length_squared() < rest_sq:
		value = target
		velocity = Vector3.ZERO

	return value


func is_at_rest() -> bool:
	var rest_sq: float = REST_EPSILON * REST_EPSILON
	return (target - value).length_squared() < rest_sq and velocity.length_squared() < rest_sq

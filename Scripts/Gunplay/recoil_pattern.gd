class_name RecoilPattern
extends Resource

## Deterministic spray pattern used by the default FIXED_PATTERN recoil mode.
## Each entry describes ONE shot of a burst:
##   x = vertical kick multiplier (1.0 == full view_pitch_deg, tapering during the spray)
##   y = horizontal swing factor in [-1, 1] (scaled by view_yaw_random_deg / gun_yaw_random_deg)
## No RNG is involved: the same shot index always returns the same step, so a burst
## fired from the same aim point always traces the same trajectory on the target board.

@export var pattern_name: String = "AR Fixed Pattern (30 rds)"

@export var steps: Array[Vector2] = [
	Vector2(1.00, 0.00),
	Vector2(1.00, 0.05),
	Vector2(0.98, 0.10),
	Vector2(0.95, 0.16),
	Vector2(0.88, 0.24),
	Vector2(0.80, 0.32),
	Vector2(0.70, 0.40),
	Vector2(0.62, 0.48),
	Vector2(0.55, 0.55),
	Vector2(0.48, 0.60),
	Vector2(0.42, 0.20),
	Vector2(0.38, -0.25),
	Vector2(0.34, -0.60),
	Vector2(0.30, -0.85),
	Vector2(0.28, -1.00),
	Vector2(0.26, -1.00),
	Vector2(0.24, -0.80),
	Vector2(0.22, -0.45),
	Vector2(0.20, 0.05),
	Vector2(0.18, 0.45),
	Vector2(0.17, 0.80),
	Vector2(0.16, 1.00),
	Vector2(0.15, 1.00),
	Vector2(0.14, 0.80),
	Vector2(0.13, 0.45),
	Vector2(0.12, 0.05),
	Vector2(0.11, -0.40),
	Vector2(0.10, -0.75),
	Vector2(0.10, -0.90),
	Vector2(0.09, -0.60),
]

## Shot index at which the tail of the pattern starts looping, keeping the vertical
## climb from snapping back to 1.0 after the magazine-length sequence is exhausted.
@export_range(0, 64, 1) var loop_start_index: int = 18


func get_length() -> int:
	return steps.size()


func get_step(index: int) -> Vector2:
	var count: int = steps.size()
	if count <= 0:
		return Vector2(1.0, 0.0)

	var safe_index: int = maxi(index, 0)
	var loop_from: int = clampi(loop_start_index, 0, count - 1)
	if safe_index >= count:
		if count - loop_from > 0:
			safe_index = loop_from + (safe_index - loop_from) % (count - loop_from)
		else:
			safe_index = count - 1
	return steps[safe_index]


func get_description() -> String:
	return RecoilLabL10n.pick("%s | %d rds | Loop %d", "%s | %d 发 | 循环起点 %d") % [pattern_name, steps.size(), loop_start_index]

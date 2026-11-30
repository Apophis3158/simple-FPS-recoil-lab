class_name RecoilPatternTracker
extends RefCounted

## Owns the burst shot index for FIXED_PATTERN mode. One advance() per fired shot,
## and a pause longer than reset_delay rewinds the pattern so every new burst starts
## from shot 0 (learnable / repeatable spray). Never uses randomness.

var pattern: RecoilPattern = null
var shot_index: int = 0
var reset_delay: float = 0.35
var _time_since_shot: float = 999.0


func configure(p_pattern: RecoilPattern, p_reset_delay: float) -> void:
	reset_delay = maxf(p_reset_delay, 0.01)
	if p_pattern != null:
		pattern = p_pattern
	elif pattern == null:
		# GunplayProfile.new() (or a profile saved before this feature) has no pattern
		# resource attached: fall back to the built-in deterministic table.
		pattern = RecoilPattern.new()


func update(delta: float) -> void:
	if pattern == null:
		configure(null, reset_delay)
	_time_since_shot += delta
	if shot_index > 0 and _time_since_shot >= reset_delay:
		reset()


## Returns the deterministic step for the upcoming shot and moves the index forward.
func advance() -> Vector2:
	if pattern == null:
		configure(null, reset_delay)
	var step: Vector2 = pattern.get_step(shot_index)
	shot_index += 1
	_time_since_shot = 0.0
	return step


func reset() -> void:
	shot_index = 0
	_time_since_shot = 0.0


func get_progress() -> String:
	if pattern == null:
		return "0/0"
	var length: int = pattern.get_length()
	return "%d/%d" % [mini(shot_index, length), maxi(length, 1)]

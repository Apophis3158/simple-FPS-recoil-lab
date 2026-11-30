class_name DeterministicJitter
extends RefCounted

## Stateless, shot-index driven pseudo-random source for FIXED_PATTERN mode.
## The same (shot_index, channel, seed) always returns the same value, so every
## visual gunplay channel (roll twist, yaw flick, X kick, spread cone, ...) can run
## at full RANDOM-mode amplitude while the burst stays perfectly reproducible.
## No RandomNumberGenerator, no time/frame dependency, no mutable state.

const DEFAULT_SEED: int = 20261130
const MASK_31: int = 0x7FFFFFFF
const SCALE_31: float = 2147483648.0


## Returns a stable float in [0.0, 1.0) for one shot / one jitter channel.
static func hash01(shot_index: int, channel: int, seed_value: int = DEFAULT_SEED) -> float:
	var h: int = (
		seed_value
		^ ((maxi(shot_index, 0) * 0x9E3779B1) & MASK_31)
		^ ((maxi(channel, 0) * 0x85EBCA6B) & MASK_31)
	) & MASK_31
	h = ((h ^ (h >> 16)) * 0x7FEB352D) & MASK_31
	h = ((h ^ (h >> 15)) * 0x846CA68B) & MASK_31
	h = h ^ (h >> 16)
	return float(h & MASK_31) / SCALE_31


## Returns a stable float in [-1.0, 1.0), the deterministic twin of randf_range(-a, a).
static func symmetric(shot_index: int, channel: int, seed_value: int = DEFAULT_SEED) -> float:
	return hash01(shot_index, channel, seed_value) * 2.0 - 1.0

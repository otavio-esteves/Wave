extends RefCounted

const SCALES := [0.67, 0.75, 0.85, 1.0]
const FRAME_BUDGET := 1.0 / 30.0
const SAMPLE_SECONDS := 0.75
const SETTLE_SECONDS := 0.85

var _level := SCALES.size() - 1
var _sample_time := 0.0
var _sample_frames := 0
var _settle_time := SETTLE_SECONDS
var _fast_windows := 0


func get_scale() -> float:
	return SCALES[_level]


func reset() -> void:
	_level = SCALES.size() - 1
	restart_sampling()


func restart_sampling() -> void:
	_sample_time = 0.0
	_sample_frames = 0
	_settle_time = SETTLE_SECONDS
	_fast_windows = 0


func observe(frame_seconds: float) -> bool:
	# A single stall should contribute only one sample to the decision.
	frame_seconds = minf(frame_seconds, 0.20)
	if _settle_time > 0.0:
		_settle_time -= frame_seconds
		return false
	_sample_time += frame_seconds
	_sample_frames += 1
	if _sample_time < SAMPLE_SECONDS:
		return false
	var frame_time := _sample_time / _sample_frames
	_sample_time = 0.0
	_sample_frames = 0
	var next_level := _level
	if frame_time > FRAME_BUDGET * 1.12 and _level > 0:
		# Pixel cost grows quadratically with scale. A second sample handles
		# the geometry cost that stays fixed when rendering fewer pixels.
		var estimate := get_scale() * sqrt(FRAME_BUDGET / frame_time)
		next_level -= 1
		while next_level > 0 and SCALES[next_level] > estimate:
			next_level -= 1
		_fast_windows = 0
	elif frame_time < FRAME_BUDGET * 0.75 and _level < SCALES.size() - 1:
		_fast_windows += 1
		if _fast_windows >= 3:
			next_level += 1
	else:
		_fast_windows = 0
	if next_level == _level:
		return false
	_level = next_level
	restart_sampling()
	return true

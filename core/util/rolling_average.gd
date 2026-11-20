@tool
class_name RollingAverage
extends RefCounted


var window_seconds: int
var _buckets: = PackedFloat64Array()
var _head: = 0
var _bucket_elapsed: = 0.0
var _covered: = 0.0
var _sum: = 0.0


func _init(window: int = 10) -> void :
	window_seconds = maxi(window, 1)
	_buckets.resize(window_seconds)


func add(amount: float) -> void :
	_buckets[_head] += amount
	_sum += amount


func advance(dt: float) -> void :
	if dt >= float(window_seconds):
		reset()
		return
	_covered = minf(_covered + dt, float(window_seconds))
	_bucket_elapsed += dt
	while _bucket_elapsed >= 1.0:
		_bucket_elapsed -= 1.0
		_head = (_head + 1) % window_seconds
		_sum -= _buckets[_head]
		_buckets[_head] = 0.0


func rate() -> float:
	if _covered <= 0.0:
		return 0.0
	return maxf(_sum, 0.0) / maxf(_covered, 1.0)


func covered_seconds() -> float:
	return _covered


func reset() -> void :
	_buckets.fill(0.0)
	_head = 0
	_bucket_elapsed = 0.0
	_covered = 0.0
	_sum = 0.0

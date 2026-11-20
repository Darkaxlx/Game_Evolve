@tool
class_name BodyVariator
extends RefCounted





const DROP_CHANCE: = 0.35


static func vary(template: BodyPlan, rng: RandomNumberGenerator, amount: float) -> BodyPlan:
	var out: = BodyPlan.new()
	out.smoothing = template.smoothing
	out.height = template.height * maxf(1.0 + rng.randfn(0.0, 0.15 * amount), 0.5)
	var aspect: = Vector2(1.0 + rng.randfn(0.0, 0.12 * amount), 1.0 + rng.randfn(0.0, 0.12 * amount))

	var moved: Array = []
	for i in template.strokes.size():
		var s: = template.strokes[i]
		var flags: = template.flags_of(i)
		if s.is_empty() or (flags & BodyPlan.FLAG_OPTIONAL != 0 and rng.randf() < DROP_CHANCE):
			moved.append(null)
			continue
		var bend: = rng.randfn(0.0, 0.5 * amount)
		var stretch: = maxf(1.0 + rng.randfn(0.0, 0.25 * amount), 0.4)
		var thick: = maxf(1.0 + rng.randfn(0.0, 0.2 * amount), 0.5)
		var swing: = rng.randfn(0.0, 0.25 * amount) if i > 0 else 0.0
		var anchor: = Vector2(s[0].x, s[0].y)
		var length: = 0.0
		for j in range(1, s.size()):
			length += Vector2(s[j].x, s[j].y).distance_to(Vector2(s[j - 1].x, s[j - 1].y))
		var along: = 0.0
		var out_s: = PackedVector3Array()
		var info: Array = []
		for j in s.size():
			if j > 0:
				along += Vector2(s[j].x, s[j].y).distance_to(Vector2(s[j - 1].x, s[j - 1].y))
			var t: = along / length if length > 0.0 else 0.0
			var q: = Vector2(s[j].x, s[j].y)
			var v: = ((q - anchor) * stretch).rotated(bend * t)
			var p: = (anchor + v).rotated(swing)
			p += Vector2(rng.randfn(0.0, 0.08 * amount), rng.randfn(0.0, 0.08 * amount)) * s[j].z
			p *= aspect
			var r: = maxf(s[j].z * thick * maxf(1.0 + rng.randfn(0.0, 0.08 * amount), 0.6), BodyPlan.MIN_RADIUS)
			out_s.append(Vector3(p.x, p.y, r))
			info.append([p - q, bend * t + swing])
		out.strokes.append(out_s)
		out.stroke_flags.append(flags & ~ BodyPlan.FLAG_OPTIONAL)
		moved.append(info)
	for deco in template.decorations:
		var placed: = _follow(template, moved, deco)
		if placed != null:
			out.decorations.append(placed)
	out.touch()
	return out




static func _follow(template: BodyPlan, moved: Array, deco: BodyDecoration) -> BodyDecoration:
	var best: = INF
	var best_i: = -1
	var best_j: = -1
	var best_flip: = false
	for i in template.strokes.size():
		var s: = template.strokes[i]
		for j in s.size():
			var q: = Vector2(s[j].x, s[j].y)
			var d: = q.distance_to(deco.at)
			if d < best:
				best = d
				best_i = i
				best_j = j
				best_flip = false
			if template.is_mirrored(i):
				var dm: = Vector2( - q.x, q.y).distance_to(deco.at)
				if dm < best:
					best = dm
					best_i = i
					best_j = j
					best_flip = true
	var out: = deco.duplicate() as BodyDecoration
	if best_i < 0:
		return out
	if moved[best_i] == null:
		return null
	var info: Array = (moved[best_i] as Array)[best_j]
	var shift: Vector2 = info[0]
	var turn: = float(info[1])
	if best_flip:
		shift.x = - shift.x
		turn = - turn
	out.at = deco.at + shift
	if deco.direction != Vector2.ZERO:
		out.direction = deco.direction.rotated(turn)
	return out

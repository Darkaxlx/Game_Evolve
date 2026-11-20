extends AbilityBehavior






const SPEED_MULT: = 2.4
const DURATION: = 0.3
const FALLOFF: = 0.75


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	var brain: PlayerBrain = host.get(&"player_brain")
	var dir: = player.facing()
	if host.has_method(&"instinct_driving") and host.call(&"instinct_driving") == true:
		if player.velocity.length_squared() > 0.0001:
			dir = player.velocity.normalized()
	elif brain != null and brain.last_intent != Vector2.ZERO:
		dir = brain.last_intent
	var speed: = player.stat(&"move_speed")
	var start: float = host.call(&"dash_reference_speed") if host.has_method(&"dash_reference_speed")\
	else Stats.block.get_base(&"move_speed")
	var mult: = 1.0 + (burst(speed, start) - 1.0) * maxf(player.stat(&"dash_mult"), 0.0)
	player.velocity = dir * speed * player.radius * mult
	player.boost = mult
	player.boost_time = DURATION
	player.invulnerable_time = maxf(player.invulnerable_time, DURATION)
	var rig: CameraRig = host.get(&"camera_rig")
	if rig != null:
		rig.shake(0.1)
	return true



static func burst(speed: float, start: float) -> float:
	var ratio: = maxf(speed / maxf(start, 1e-06), 1.0)
	return 1.0 + (SPEED_MULT - 1.0) * pow(ratio, - FALLOFF)

extends AbilityBehavior







const LUNGE: = 1.6
const LUNGE_TIME: = 0.15

const ARC: = 0.25
const MAX_TARGETS: = 3


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen


func cooldown_mult(host: Node) -> float:
	return float((host.call(&"attack_style") as Dictionary).get("cooldown", 1.0))


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	var creatures: CreatureField = host.get(&"creature_field")
	var style: Dictionary = host.call(&"attack_style")
	var facing: = player.facing()
	player.boost = LUNGE
	player.boost_time = LUNGE_TIME
	player.velocity += facing * player.stat(&"move_speed") * player.radius * (LUNGE - 1.0)
	var reach: = float(style.reach) * player.radius
	var damage: = float(style.damage) * player.size * player.stat(&"weapon_damage_mult")
	var hits: = 0
	if creatures != null:
		var targets: = creatures.nearby(player.plane_position(), reach + player.radius)
		targets.sort_custom( func(a: Organism, b: Organism) -> bool:
			return a.plane_position().distance_squared_to(player.plane_position()) < b.plane_position().distance_squared_to(player.plane_position()))
		for o in targets:
			if o == player or hits >= MAX_TARGETS:
				continue
			var to: = o.plane_position() - player.plane_position()
			if to.length() - o.radius > reach:
				continue
			if to.length() > player.radius * 0.3 and to.normalized().dot(facing) < ARC:
				continue


			if o.has_meta(&"friendly") and (hits > 0 or (host.has_method(&"instinct_driving") and host.call(&"instinct_driving") == true)):
				continue


			if o.has_meta(&"spared") and (host.has_method(&"instinct_driving") and host.call(&"instinct_driving") == true)\
			and int(host.get(&"instinct_stance")) != InstinctBrain.Stance.AGGRESSIVE:
				continue
			creatures.player_hit(o, damage, float(style.knockback), int(style.weapon), true)
			hits += 1
	if str(style.kind) == "hand" and player.body is CreatureBody:
		(player.body as CreatureBody).rig.strike()
	if hits > 0:
		EventBus.sound_requested.emit(&"bite")
	return true

extends AbilityBehavior




const DURATION: = 0.45
const SPEED_MULT: = 3.0


const HEIGHT_RADII: = 0.9
const LANDING_RADII: = 1.4

const DAMAGE: = 1.2
const PER_JUMP: = 0.15
const KNOCKBACK: = 9.0

var _left: = 0.0


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen and _left <= 0.0


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	var brain: PlayerBrain = host.get(&"player_brain")
	var dir: = player.facing()
	if brain != null and brain.last_intent != Vector2.ZERO:
		dir = brain.last_intent.normalized()
	player.velocity = dir * player.stat(&"move_speed") * player.radius * SPEED_MULT
	player.boost = SPEED_MULT
	player.boost_time = DURATION
	_left = DURATION
	return true


func process(host: Node, delta: float) -> void :
	if _left <= 0.0:
		return
	var player: Organism = host.get(&"player")
	_left -= TimeManager.sim_delta(delta)
	var t: = clampf(1.0 - _left / DURATION, 0.0, 1.0)
	_set_hop(player, sin(PI * t) * HEIGHT_RADII * player.radius)
	if _left <= 0.0:
		_set_hop(player, 0.0)
		_land(host, player)


func clear(host: Node) -> void :
	if _left > 0.0:
		_set_hop(host.get(&"player"), 0.0)
	_left = 0.0


func _land(host: Node, player: Organism) -> void :
	var creatures: CreatureField = host.get(&"creature_field")
	var at: = player.plane_position() + player.facing() * player.radius
	var reach: = player.radius * LANDING_RADII
	var levels: Dictionary = host.call(&"skill_totals") if host.has_method(&"skill_totals") else {}
	var damage: = DAMAGE * player.size * player.stat(&"weapon_damage_mult") * (1.0 + PER_JUMP * float(levels.get(&"jump", 0)))
	if creatures != null:
		for o in creatures.nearby(at, reach):
			if o == player:
				continue
			var dir: = o.plane_position() - player.plane_position()
			dir = dir.normalized() if dir.length_squared() > 1e-08 else player.facing()
			o.apply_knockback(Combat.knockback(dir, KNOCKBACK, o.radius, player.size, o.size), 0.4)
			if o.body != null and o.body.has_method(&"hit_flash"):
				o.body.call(&"hit_flash")

		creatures.poison(at, reach, damage, 1.0)
	var rig: CameraRig = host.get(&"camera_rig")
	if rig != null:
		rig.shake(0.2)
	EventBus.sound_requested.emit(&"bite")


static func _set_hop(player: Organism, height: float) -> void :
	if player != null and player.body is CreatureBody:
		(player.body as CreatureBody).hop = height

@tool
class_name MicroRules
extends RefCounted





enum Relation{
	CAN_ENGULF, 
	EVEN, 
	ENGULFED_BY, 
}

const ENGULF_RATIO: = 0.8



static func can_engulf(eater_size: float, food_size: float, ratio: float = ENGULF_RATIO) -> bool:
	return food_size < ratio * eater_size



static func relation(a_size: float, b_size: float) -> Relation:
	if can_engulf(a_size, b_size):
		return Relation.CAN_ENGULF
	if can_engulf(b_size, a_size):
		return Relation.ENGULFED_BY
	return Relation.EVEN





const BIG_BITE: = 1.5



static func size_bite_mult(attacker: float, you: float) -> float:
	if you <= 0.0:
		return 1.0
	var t: = clampf((attacker / you - ENGULF_RATIO) / (1.0 - ENGULF_RATIO), 0.0, 1.0)
	return lerpf(1.0, BIG_BITE, t)



static func radius_for_size(size: float, radius_per_sqrt_size: float = 0.5) -> float:
	return radius_per_sqrt_size * sqrt(maxf(size, 0.0))





static func food_mult(tags: Array[StringName], stat: Callable, diet_mult: float = 1.0) -> float:
	var mult: float = float(stat.call(&"biomass_gain_mult")) * diet_mult
	if tags.has(&"plant"):
		mult *= float(stat.call(&"plant_mult"))
	if tags.has(&"meat"):
		mult *= float(stat.call(&"meat_mult"))
	if tags.has(&"prey"):
		mult *= float(stat.call(&"prey_biomass_mult"))
	return mult






const SEED_DNA_PER_TIER: = 0.5
const SEED_DNA_LAST_TIER: = 4


static func seed_dna(base: float, tier: int) -> float:
	return base * maxf(1.0 + SEED_DNA_PER_TIER * (mini(tier, SEED_DNA_LAST_TIER) - 2), 1.0)












const PERK_STATS: Array[StringName] = [&"grazer_plants", &"grazer_wall", &"grazer_spines", &"grazer_seeds", 
	&"grazer_settle", &"hunter_meat", &"hunter_bite", &"hunter_engulf"]

const MAX_WALL: = 0.75




static func diet_perks(diet: StringName, stat: Callable) -> Array:
	var add: = StatModifierEffect.Op.ADD_PCT
	match diet:
		Diet.HERBIVORE:
			return [
				{"stat": &"plant_mult", "op": add, "value": float(stat.call(&"grazer_plants"))}, 
				{"stat": &"damage_taken_mult", "op": StatModifierEffect.Op.MULT, 
					"value": 1.0 - clampf(float(stat.call(&"grazer_wall")), 0.0, MAX_WALL)}, 
				{"stat": &"contact_damage", "op": add, "value": float(stat.call(&"grazer_spines"))}, 
				{"stat": &"seed_dna_mult", "op": add, "value": float(stat.call(&"grazer_seeds"))}, 
				{"stat": &"graze_bonus", "op": StatModifierEffect.Op.FLAT, "value": float(stat.call(&"grazer_settle"))}, 
			]
		Diet.CARNIVORE:
			return [
				{"stat": &"meat_mult", "op": add, "value": float(stat.call(&"hunter_meat"))}, 
				{"stat": &"bite_damage", "op": add, "value": float(stat.call(&"hunter_bite"))}, 
				{"stat": &"engulf_ratio", "op": StatModifierEffect.Op.FLAT, "value": float(stat.call(&"hunter_engulf"))}, 
			]
	return []



static func diet_perk_text(diet: StringName, stat: Callable) -> String:
	var pct: = func(id: StringName) -> int: return roundi(float(stat.call(id)) * 100.0)
	match diet:
		Diet.HERBIVORE:
			var plants: int = pct.call(&"grazer_plants")
			return "Herbivore perks: %syou take %d%% less damage, your spikes hit %d%% harder, seed pods give %d%% more DNA, and settling in to graze a plant too big to swallow pays you +%d%% more." % [
				("plants are worth %d%% more, " % plants) if plants > 0 else "", 
				roundi(clampf(float(stat.call(&"grazer_wall")), 0.0, MAX_WALL) * 100.0), 
				pct.call(&"grazer_spines"), pct.call(&"grazer_seeds"), 
				pct.call(&"grazer_settle")]
		Diet.CARNIVORE:
			var text: = "Carnivore perks: meat is worth %d%% more and your bites hit %d%% harder" % [
				pct.call(&"hunter_meat"), pct.call(&"hunter_bite")]
			var engulf: int = pct.call(&"hunter_engulf")
			return text + (", and you swallow cells %d%% of your Size bigger." % engulf if engulf > 0 else ".")
	return ""








const BASK_SHARE: = 2.0
const BASK_MAX_RATIO: = 1.5


static func bask_rate(forage_rate: float, photo: float, full: float) -> float:
	if forage_rate <= 0.0 or photo <= 0.0 or full <= 0.0:
		return 0.0
	return forage_rate * BASK_SHARE * clampf(photo / full, 0.0, BASK_MAX_RATIO)



static func max_hp(size: float, stat: Callable) -> float:
	return 10.0 * size * float(stat.call(&"max_hp_mult"))

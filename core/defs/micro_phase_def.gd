@tool
class_name MicroPhaseDef
extends PhaseDef





@export var grow_base_cost: float = 10.0
@export var grow_cost_growth: float = 1.3


@export var late_growth_from: int = 0
@export var late_cost_growth: float = 1.3



@export var body_growth_from: int = 0
@export var body_cost_growth: float = 1.3



@export var body_cost_mult: float = 1.0



@export var body_growth_until: int = 0
@export var size_per_level: float = 1.1

@export var radius_per_sqrt_size: float = 0.5

@export var camera_distance_radii: float = 14.0

@export var active_radius_radii: float = 40.0

@export_group("Ecosystem bands")




@export var swarm_band: = Vector2(0.03, 0.15)
@export var swarm_count: int = 12
@export var prey_band: = Vector2(0.15, 0.75)
@export var prey_count: int = 10
@export var peer_band: = Vector2(0.8, 1.25)
@export var peer_count: int = 4


@export var threat_band: = Vector2(1.3, 3.5)
@export var threat_count: int = 4
@export var giant_band: = Vector2(3.5, 12.0)
@export var giant_count: int = 4

@export var giant_tier_lookahead: int = 2

@export var giant_depth_radii: float = 6.0

@export_group("Diet")

@export var omnivore_mult: float = 0.75

@export_group("DNA")

@export var discovery_dna: float = 3.0

@export_group("Colony")


@export var colony_base_rate: float = 2.0
@export var colony_size_exponent: float = 1.5
@export var bud_base_cost: float = 100000.0
@export var bud_cost_growth: float = 1.6

@export var daughter_radius_ratio: float = 0.42


func size_for_level(level: int) -> float:
	return pow(size_per_level, level)


func grow_cost(level: int, cost_mult: float = 1.0) -> float:
	var early: = level if late_growth_from <= 0 else mini(level, late_growth_from)
	var late: = level if body_growth_from <= 0 else maxi(mini(level, body_growth_from), early)
	var body_end: = level if body_growth_until <= 0 else maxi(mini(level, body_growth_until), late)
	var body: = body_cost_mult if body_growth_from > 0 and level >= body_growth_from else 1.0
	return grow_base_cost * pow(grow_cost_growth, early) * pow(late_cost_growth, late - early)\
	* pow(body_cost_growth, body_end - late) * pow(late_cost_growth, level - body_end) * body * cost_mult


func radius_for_size(size: float) -> float:
	return radius_per_sqrt_size * sqrt(maxf(size, 0.0))

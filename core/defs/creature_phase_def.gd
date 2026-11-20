@tool
class_name CreaturePhaseDef
extends PhaseDef



@export_group("Mass")

@export var mass_start_g: float = 20.0

@export var mass_start_max_g: float = 40.0


@export var emergence_size: float = 25000.0

@export var radius_coeff: float = 0.5

@export_group("Growing")

@export var mass_per_grow: float = 1.12




@export var grow_base_cost: float = 200000000.0
@export var grow_cost_growth: float = 1.198

@export_group("Cellular Metabolism")


@export var kleiber_exponent: float = 0.85









@export var cell_reference: float = 9500000.0
@export var cell_output: float = 600000.0


@export var cell_reference_before: float = 600000.0
@export var cell_carry_exponent: float = 0.5

@export var biomass_carry_cap: float = 1000000000.0

@export var reserve_bonus_per_decade: float = 0.1

@export_group("On land")

@export var camera_pitch: float = 45.0
@export var camera_distance_radii: float = 11.0
@export var camera_pitch_min: float = 10.0
@export var camera_pitch_max: float = 70.0

@export var camera_idle_return: float = 6.0


@export var ground_drag_mult: float = 3.0


@export var land_speed_mult: float = 0.5
@export var ground_thrust_mult: float = 2.5

@export var legless_speed: float = 0.35

@export var extra_pair_speed: float = 0.08
@export var max_extra_pairs: int = 3

@export var max_reach_speed: float = 1.6

@export var max_shapes: int = 16


@export var complexity_budget: int = 20
@export var organ_slots: int = 4



@export var omnivore_mult: float = 0.8


@export var swallow_ratio_mult: float = 0.2

@export var active_radius_radii: float = 40.0

@export var spawns: Array[SpawnEntry] = []

@export_group("Day and night")


@export var day_seconds: float = 600.0
@export var dusk_seconds: float = 60.0
@export var night_seconds: float = 180.0
@export var dawn_seconds: float = 60.0


@export var dusk_sight_loss: int = 1
@export var night_sight_loss: int = 2

@export var night_slowdown: float = 0.15

@export var night_eyes_level: int = 3

@export_group("Kin and the brood")


@export var brood_rate: float = 60.0
@export var brood_exponent: float = 1.2


@export var egg_base: float = 30000.0
@export var egg_growth: float = 1.6
@export var hatch_seconds: float = 180.0


@export var pack_damage: float = 0.4
@export var pack_meal_bonus: float = 0.08

@export_group("The grove (a herbivore's)")




@export var grove_rate: float = 30.0
@export var grove_base_cost: float = 20000.0
@export var grove_growth: float = 1.7
@export var grove_grow_seconds: float = 240.0
@export var grove_cap: int = 4

@export_group("Other species")


@export var ally_rate: float = 90.0
@export var allied_species_bonus: float = 0.5


@export var sociable_delay: float = 3.0
@export var sociable_per_level: float = 0.6



func start_mass(tide_pool_size: float) -> float:
	var k: = pow(maxf(tide_pool_size, 1.0) / emergence_size, 1.0 / 3.0)
	return clampf(mass_start_g * k, mass_start_g, mass_start_max_g)


func radius_for_mass(mass: float) -> float:
	return radius_coeff * pow(maxf(mass, 0.001), 1.0 / 3.0)



func metabolism_scale(mass: float, mass0: float) -> float:
	return pow(maxf(mass, 0.001) / maxf(mass0, 0.001), kleiber_exponent)




func carried_cells(carried: float, left_at: float = 0.0) -> float:
	var typical: = cell_reference_before if left_at > 0.0 and left_at < emergence_size else cell_reference
	if carried <= 0.0 or typical <= 0.0:
		return maxf(carried, 0.0)
	return cell_output * pow(carried / typical, cell_carry_exponent)



func reserve_bonus(carried: float) -> float:
	if carried <= biomass_carry_cap or biomass_carry_cap <= 0.0:
		return 0.0
	return reserve_bonus_per_decade * log(carried / biomass_carry_cap) / log(10.0)


func grow_cost(level: int) -> float:
	return grow_base_cost * pow(grow_cost_growth, level)


func mass_at(mass0: float, level: int) -> float:
	return mass0 * pow(mass_per_grow, level)



func time_of_day(anchor: float) -> TimeOfDay:
	return TimeOfDay.new(day_seconds, dusk_seconds, night_seconds, dawn_seconds, anchor)



func brood_rate_at(mass: float) -> float:
	return brood_rate * pow(maxf(mass, 0.0), brood_exponent)



func ally_rate_at(mass: float, species_allied: = false) -> float:
	return ally_rate * pow(maxf(mass, 0.0), brood_exponent) * (1.0 + allied_species_bonus if species_allied else 1.0)



func grove_rate_at(mass: float) -> float:
	return grove_rate * pow(maxf(mass, 0.0), brood_exponent)



func grove_cost(mass: float, trees: int) -> float:
	return grove_base_cost * pow(maxf(mass, 0.0), brood_exponent) * pow(grove_growth, maxi(trees, 0))



func egg_cost(mass: float, young: int) -> float:
	return egg_base * pow(maxf(mass, 0.0), brood_exponent) * pow(egg_growth, maxi(young, 0))

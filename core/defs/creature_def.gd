@tool
class_name CreatureDef
extends BaseDef





enum Role{PREY, PREDATOR, HAZARD}

@export var role: Role = Role.PREY

@export var size: float = 2.5

@export var size_min: float = 2.0
@export var size_max: float = 3.0


@export var min_tier: int = 1

@export var spawn_weight: float = 1.0

@export var speed: float = 3.0

@export var sense_radii: float = 7.0

@export var flees: bool = true

@export var diet: Array[StringName] = [&"plant"]

@export var hunts: bool = false

@export var chase_duration: float = 4.0
@export var rest_duration: float = 3.0



@export var bite_per_size: float = 0.8
@export var bite_cooldown: float = 1.2

@export var knockback: float = 7.0
@export var hp_mult: float = 1.0
@export var dna: float = 1.0
@export var biomass_per_size: float = 10.0
@export var biomass_exponent: float = 1.6
@export var tags: Array[StringName] = [&"meat", &"prey"]

@export_group("Special")


@export var apex: bool = false
@export var apex_size_ratio: float = 1.6

@export var home_zone: StringName

@export var sting_reach: float = 0.0


@export var lunge_windup: float = 0.0
@export var lunge_time: float = 0.6
@export var lunge_speed_mult: float = 4.0
@export var lunge_damage_seconds: float = 4.0
@export var lunge_knockback: float = 16.0

@export var thorns: bool = false

@export var passive: bool = false

@export var regen_pct: float = 0.0


@export var zones: Array[StringName] = []

@export var venom: float = 0.0

@export_group("Land")


@export var herd: bool = false

@export var nocturnal: bool = false

@export var cold_blooded: bool = false

@export_group("Nesting")

@export var nesting: bool = false


@export var displays: Dictionary = {}

@export var nest_members: Vector2i = Vector2i(3, 5)


@export var trophy: Array[Dictionary] = []
@export var trophy_text: String = ""

@export_group("Look")
@export var body_color: Color = Color(0.25, 0.3, 0.6)
@export var inner_color: Color = Color(0.6, 0.7, 1.0)
@export var rim_color: Color = Color(0.5, 0.6, 1.0)


@export var body_plan: BodyPlan

@export_range(0.0, 1.0) var body_variation: float = 0.25


@export var land_body: Dictionary = {}



func biomass_value(at_size: float = -1.0) -> float:
	return roundf(biomass_per_size * pow(_s(at_size), biomass_exponent))



func dna_value(_at_size: float = -1.0) -> float:
	return dna




const HP_PER_SIZE: = 7.0


func max_hp(at_size: float = -1.0) -> float:
	return HP_PER_SIZE * _s(at_size) * hp_mult


func bite_dps(at_size: float = -1.0) -> float:
	return bite_per_size * _s(at_size)



func bite_damage(at_size: float = -1.0) -> float:
	return bite_dps(at_size) * bite_cooldown


func _s(at_size: float) -> float:
	return at_size if at_size > 0.0 else size



func lunge_reach(radius: float) -> float:
	return speed * lunge_speed_mult * radius * lunge_time



func liking(display: StringName) -> float:
	return float(displays.get(display, 1.0))



func get_stat(stat: StringName) -> float:
	match stat:
		&"move_speed":
			return speed
		&"thrust":
			return speed * 2.5
		&"water_drag":
			return 3.0
		&"turn_rate":
			return 5.0
	return 0.0

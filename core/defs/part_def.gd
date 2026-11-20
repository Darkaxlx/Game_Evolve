@tool
class_name PartDef
extends BaseDef





enum Visual{
	FLAGELLUM, CILIA, SPIKE, JAW, FILTER, EYESPOT, ARMOR, 
	MITOCHONDRIA, CHLOROPLAST, NUCLEUS, VACUOLE, TOXIN_GLAND, 
	PROBOSCIS, JET, ELECTRIC, PHOTOPHORE, LYSOSOME, RIBOSOME, GOLGI, CENTROSOME, 

	EAR, NOSE, VOCAL_SAC, CREST, FRILL, TAIL, 

	PECTORAL_FIN, DORSAL_FIN, TAIL_FIN, HINGED_JAW, 

	LOBE_FIN, 
}


const SKILLS: Array[StringName] = [&"bite", &"charge", &"strike", &"sing", &"dance", &"charm", &"pose", 
	&"sprint", &"jump", &"sight", &"hearing", &"smell"]
const SKILL_NAMES: = {&"bite": "Bite", &"charge": "Charge", &"strike": "Strike", &"sing": "Sing", &"dance": "Dance", 
	&"charm": "Charm", &"pose": "Pose", &"sprint": "Sprint", &"jump": "Jump", &"sight": "Sight", &"hearing": "Hearing", 
	&"smell": "Smell"}







enum Weapon{NONE, BITE, RAM, PIERCE, ZAP}


@export var socket_tags: Array[StringName] = [&"side"]

@export var reveal_when: ConditionDef
@export var unlock_cost: float = 15.0

@export var level_cost_base: float = 10.0
@export var level_cost_growth: float = 1.6
@export var max_level: int = 5

@export var effects: Array[EffectDef] = []

@export var per_level_effects: Array[EffectDef] = []

@export var ability: StringName



@export var ancestor: StringName

@export var skills: Dictionary = {}


@export var find_when: ConditionDef
@export var visual: Visual = Visual.SPIKE
@export var color: Color = Color(0.8, 1.0, 0.9)

@export_group("Diet & combat")


@export var diet_tag: StringName


@export var weapon: Weapon = Weapon.NONE

@export var strike_cooldown: float = 0.9

@export var knockback: float = 6.0


@export var hold_time: float = 0.0


func is_internal() -> bool:
	return socket_tags.has(&"internal")


func fits(socket_tag: StringName) -> bool:
	return socket_tags.has(socket_tag)



func skill_level(skill: StringName, level: int) -> int:
	var base: = int(skills.get(skill, 0))
	@warning_ignore("integer_division")
	return base + (maxi(level, 1) - 1) / 2 if base > 0 else 0


func level_cost(level: int) -> float:
	return level_cost_base * pow(level_cost_growth, level)



static func damage_stat(kind: Weapon) -> StringName:
	match kind:
		Weapon.BITE:
			return &"bite_damage"
		Weapon.PIERCE:
			return &"pierce_damage"
		Weapon.ZAP:
			return &"shock_damage"
	return &"contact_damage"

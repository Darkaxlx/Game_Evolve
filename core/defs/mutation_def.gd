@tool
class_name MutationDef
extends BaseDef






enum Kind{OFFENSE, DEFENSE, ECONOMY, IDLE, COLONY, UTILITY}

@export var kind: Kind = Kind.ECONOMY
@export var effects: Array[EffectDef] = []

@export var offer_when: ConditionDef

@export var excludes: Array[StringName] = []

@export var color: Color = Color(0.8, 0.6, 1.0)

@export var carry: Carry.Mode = Carry.Mode.KEEP


func carry_mode() -> Carry.Mode:
	return Carry.Mode.KEEP if carry == Carry.Mode.AUTO else carry


static func kind_label(k: Kind) -> String:
	match k:
		Kind.OFFENSE:
			return "Offense"
		Kind.DEFENSE:
			return "Defense"
		Kind.IDLE:
			return "Idle"
		Kind.COLONY:
			return "Colony"
		Kind.UTILITY:
			return "Utility"
	return "Economy"

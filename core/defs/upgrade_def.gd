@tool
class_name UpgradeDef
extends BaseDef



@export var category: StringName = &"adaptation"
@export var cost_resource: StringName = &"biomass"
@export var base_cost: float = 10.0
@export var cost_growth: float = 1.15

@export var max_level: int = -1

@export var effects: Array[EffectDef] = []

@export var reveal_when: ConditionDef

@export var unlock_when: ConditionDef


@export var offline_eff_stat: StringName

@export var carry: Carry.Mode = Carry.Mode.AUTO




const CARRY_BY_CATEGORY: = {
	&"adaptation": Carry.Mode.HERITAGE, 
	&"tissue": Carry.Mode.HERITAGE, 
	&"process": Carry.Mode.STAGE, 
	&"cell": Carry.Mode.STAGE, 
	&"sense": Carry.Mode.KEEP, 
	&"instinct": Carry.Mode.KEEP, 
	&"gene": Carry.Mode.KEEP, 
	&"gene_herbivore": Carry.Mode.KEEP, 
	&"gene_carnivore": Carry.Mode.KEEP, 
	&"gene_omnivore": Carry.Mode.KEEP, 
}


func carry_mode() -> Carry.Mode:
	if carry != Carry.Mode.AUTO:
		return carry
	return CARRY_BY_CATEGORY.get(category, Carry.Mode.STAGE)


func is_maxed(level: int) -> bool:
	return max_level >= 0 and level >= max_level


func remaining_levels(level: int) -> int:
	return 2147483647 if max_level < 0 else maxi(max_level - level, 0)


func cost_for(level: int, count: int = 1) -> float:
	return CostMath.bulk_cost(base_cost, cost_growth, level, count)


func max_affordable(level: int, money: float) -> int:
	return CostMath.max_affordable(base_cost, cost_growth, level, money, max_level)



func describe_change(level: int) -> String:
	var parts: PackedStringArray = []
	for effect in effects:
		if effect == null:
			continue
		var now: = effect.format_total(level)
		var next: = effect.format_total(level + 1)
		var part: = now if is_maxed(level) else "%s → %s" % [now, next]

		if not parts.has(part):
			parts.append(part)
	return ", ".join(parts)

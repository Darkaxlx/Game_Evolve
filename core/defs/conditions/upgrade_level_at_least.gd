@tool
class_name UpgradeLevelAtLeast
extends ConditionDef


@export var upgrade: StringName
@export var level: int = 1


func is_met(ctx: GameContext) -> bool:
	return ctx.get_upgrade_level(upgrade) >= level


func progress(ctx: GameContext) -> float:
	return 1.0 if level <= 0 else clampf(float(ctx.get_upgrade_level(upgrade)) / level, 0.0, 1.0)


func describe() -> String:
	return "%s level %d" % [String(upgrade).capitalize(), level]

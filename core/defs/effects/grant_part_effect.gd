@tool
class_name GrantPartEffect
extends EffectDef


@export var part: StringName


func apply_once(ctx: GameContext) -> void :
	ctx.grant_part(part)


func format_total(_level: int) -> String:
	return "New part: %s" % String(part).capitalize()

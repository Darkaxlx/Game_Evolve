@tool
class_name GrantResourceEffect
extends EffectDef


@export var resource: StringName = &"biomass"
@export var amount: float = 10.0


func apply_once(ctx: GameContext) -> void :
	ctx.grant_resource(resource, amount, &"reward")


func format_total(_level: int) -> String:

	var res_name: = String(resource)
	res_name = res_name.to_upper() if res_name.length() <= 3 else res_name.capitalize()
	return "+%s %s" % [NumberFormatter.format(amount), res_name]

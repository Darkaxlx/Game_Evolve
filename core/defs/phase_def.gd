@tool
class_name PhaseDef
extends BaseDef





@export_file("*.tscn") var scene_path: String = ""

@export_dir var content_dir: String = ""

@export var hud_script: Script

@export var next_phase: StringName


@export var debug_only: bool = false


@export var heritage_strength: float = 0.5

@export var click_sound: String = "absorb"

@export_group("Completion")

@export var exit_title: String = ""

@export var exit_action: String = ""

@export var exit_requirements: Array[ConditionDef] = []

@export var exit_feature: StringName


@export var arrival_notice_title: String = ""
@export_multiline var arrival_notice: String = ""

@export_multiline var leave_note: String = "This stage stays behind. Everything you built comes with you."

@export_group("Mutations")

@export var mutation_picks: Array[ConditionDef] = []

@export var mutation_offers: int = 3

@export var mutation_reroll_cost: float = 10.0
@export var mutation_reroll_growth: float = 1.5


func exit_ready(ctx: GameContext) -> bool:
	for c in exit_requirements:
		if c != null and not c.is_met(ctx):
			return false
	return not exit_requirements.is_empty()


func get_exit_title() -> String:
	return tr(exit_title) if not exit_title.is_empty() else get_title()

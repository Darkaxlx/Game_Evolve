extends Node


@warning_ignore_start("unused_signal")

signal resource_changed(id: StringName, amount: float, delta: float, source: StringName)
signal upgrade_purchased(id: StringName, level: int)
signal stat_changed(stat: StringName, value: float)
signal feature_revealed(feature_id: StringName)
signal milestone_completed(id: StringName)
signal tier_reached(tier_index: int)
signal size_changed(size: float, growth_level: int)
signal grow_requested()


signal mass_placed(ratio: float)
signal food_eaten(food_id: StringName, amount: float)
signal creature_engulfed(creature_id: StringName, biomass: float, dna: float)
signal creature_killed(creature_id: StringName)
signal player_hurt(damage: float, hp_fraction: float)
signal player_ruptured(lost_biomass: float)
signal player_reformed()
signal zone_changed(zone_id: StringName)

signal sockets_changed()

signal parts_changed()

signal body_changed()
signal layout_swapped(layout_id: StringName)
signal ability_used(ability_id: StringName)
signal editor_toggled(open: bool)

signal auto_toggle_requested()
signal bloom_started(center: Vector3)
signal bloom_ended(eaten: int)
signal mutagen_collected(dna: float)
signal control_changed(driver: StringName)
signal offline_progress_applied(report: Dictionary)

signal phase_exit_requested()

signal phase_completed(phase_id: StringName)

signal phase_sandbox_requested()

signal phase_advance_requested(to_id: StringName)
signal phase_changed(from_id: StringName, to_id: StringName)

signal cinematic_changed(active: bool)

signal caption_requested(text: String, seconds: float)

signal bud_requested()
signal colony_changed(count: int)
signal save_completed(ok: bool)
signal save_loaded()
signal game_started()

signal economy_tick(dt: float)
signal toast_requested(text: String)

signal mutation_offered()
signal mutation_chosen(id: StringName)

signal absorb_requested()
signal absorbed(amount: float)

signal world_event(id: StringName, at: Vector3)

@warning_ignore_restore("unused_signal")

signal sound_requested(id: StringName)

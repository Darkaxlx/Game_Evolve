@tool
extends McpTestSuite




func suite_name() -> String:
	return "senses"


func test_wide_field_widens_the_zoom() -> void :
	var wide: = ContentDB.get_def(&"UpgradeDef", &"wide_field") as UpgradeDef
	var stat: = ContentDB.get_def(&"StatDef", &"zoom_range") as StatDef
	assert_eq(wide.category, &"sense", "listed with the Senses")
	assert_eq(stat.base_value, CameraRig.MAX_ZOOM, "without it, as before")
	var top: = stat.base_value
	for e in wide.effects:
		top += (e as StatModifierEffect).value * wide.max_level
	assert_true(top >= 2.2 and top <= 2.6, "all of it: zoom out to about 2.4× (%.2f)" % top)
	assert_eq(wide.carry_mode(), Carry.Mode.KEEP, "and on land too, as every Sense")


func test_the_camera_keeps_to_its_range() -> void :
	var rig: = track(CameraRig.new()) as CameraRig
	rig.zoom = 1.6
	rig.max_zoom = 2.4
	assert_eq(rig.max_zoom, 2.4)
	rig.max_zoom = 1.2
	assert_eq(rig.zoom, 1.2, "a narrower range pulls the camera in")
	rig.max_zoom = 0.1
	assert_eq(rig.max_zoom, CameraRig.MIN_ZOOM, "never narrower than the closest zoom")


func test_senses_have_their_own_tab() -> void :
	var feature: = ContentDB.get_def(&"FeatureDef", &"panel_senses")
	assert_true(feature != null, "a Senses tab")
	var metabolism: = ContentDB.get_def(&"FeatureDef", &"panel_metabolism") as FeatureDef
	assert_eq((feature.reveal_when as UpgradeLevelAtLeast).upgrade, (metabolism.reveal_when as UpgradeLevelAtLeast).upgrade, 
		"it shows when Metabolism does: the first Sense bought")

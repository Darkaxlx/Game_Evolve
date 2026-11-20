@tool
class_name SkinMaterialDef
extends BaseDef






enum Pattern{SMOOTH, SCALES, PLATES, FUR, HIDE, SHELL, SPOTS, GLOW}


@export_range(0, 7) var slot: int = 0
@export var pattern: Pattern = Pattern.SMOOTH

@export var tint: Color = Color.WHITE

@export var pattern_scale: float = 6.0
@export var pattern_strength: float = 0.5
@export_range(0.0, 1.0) var roughness: float = 0.6
@export_range(0.0, 1.0) var specular: float = 0.35

@export var glow: float = 0.0

@export var swatch: Color = Color(0.6, 0.6, 0.6)

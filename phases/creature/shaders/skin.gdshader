// A creature's skin (docs/CREATURE_STAGE.md §6.1): lit like solid flesh, not the tide pool's
// glowing membrane. The body's colors (from the Legacy hue) run dark on the back and pale
// on the belly; on top of them each shape wears a material (SkinMaterialDef): smooth skin,
// scales, armor plates, fur, hide, shell, spots or glow. The mesh carries how much of each
// of the 8 material slots every vertex shows (COLOR = slots 0-3, UV = 4-5, UV2 = 6-7), so
// materials blend where the shapes merge.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

#include "res://phases/creature/shaders/skin.gdshaderinc"

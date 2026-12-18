# Increvolve

> For detailed project documentation, controls, and the Obsidian vault guide, see [`CORE.MD`](CORE.MD).

## Game concept

**Increvolve** is a **3D evolutionary incremental / creature-builder simulation** built in Godot 4. Starting from a minimal text clicker, the player absorbs biomass, unlocks senses and organs, sculpts custom cell and creature bodies, hunts or browses across tide pools and an island ecosystem, and carries genetic heritage into successive evolutionary stages.

## Current progress

- [x] **Opening text clicker & economy:** The "Absorb" button, automated biomass processes, DNA/biomass wallet (`core/autoload/economy.gd`), and cost-scaling formulas (`core/util/cost_math.gd`) are implemented and functional.
- [x] **Micro stage tide pool gameplay (`phases/micro/micro_phase.gd`):** 3D swimming (`WASD` / arrows / LMB), dash (`Space`), dynamic world/camera scaling, food attraction and predation, mutations (`M`), abilities (`Q`/`E`), Instinct autopilot (`T`), and layout swapping (`K`) work.
- [x] **Progressive vision system (`phases/micro/vision_filter.gd`):** All 5 sensory tiers (`photoreceptors` through `crystalline_lens`) smoothly transition shader effects from darkness and pixelation to full color.
- [x] **Cell Evolution Editor (`ui/evolution_editor.gd`):** Freehand 2D SDF clay body sculpting (`core/systems/body_mesher.gd`) and socketed organelle placement work.
- [x] **Save system & offline progress (`core/autoload/save_manager.gd`, `core/autoload/offline_progress.gd`):** Desktop JSON profiles, Web `localStorage` hooks, phase backups, and offline resource calculation work.
- [x] **Data-driven content & tests (`tools/gen_content.gd`, `tools/gen_audio.gd`, `tests/`):** 576 `.tres` definitions, procedural audio generation, headless pacing simulators, and 48 `McpTestSuite` test suites are in place.
- [ ] **Creature stage (Partial — early alpha in `phases/creature/creature_phase.gd`):** Island awakening, 3D metaball Creature Editor (`ui/creature_editor.gd` + `PrimMesher`), procedural limb rigging (`LegRig`), orbit camera with DoF toggle (`LandDof`), bite-by-bite feeding (`CarcassField`), nest courtship (`C`), pack calling (`G`), social displays (`1–4`), and Instinct stances (`T`/`Y`) are implemented; balance tuning, edge-case bug fixes, and WebGL DoF performance optimization remain unfinished.
- [ ] **Tribe stage (`&"tribe"`):** Referenced as `next_phase` in `content/global/phases/creature.tres`, but the scene and phase implementation do not exist yet (falls back to `phase_sandbox_requested` in `main.gd`).
- [ ] **Mobile / touch browser support:** Built for desktop browsers; responsive touch controls and mobile UI scaling are not implemented yet.
- [ ] **Live CI verification of GDScript type-inference fixes:** Static checks pass after recent `bool` / type-inference parser fixes, but running the full Godot headless test suite in CI remains to be done.

## Prototype screenshots

![Micro stage tide pool view](screenshots/micro_stage.png)  
*Micro stage in the Shallows tide pool: the player's cell (equipped with a jaw and flagellum) hunts nearby microorganisms and absorbs nutrients while HUD counters track Biomass, DNA, Size, and Membrane HP.*

![Creature stage island shoreline view](screenshots/creature_stage.jpg)  
*Creature stage on land (T3 Amniote, Generation 2): a procedurally meshed 3D creature with dorsal plates navigates the island shoreline alongside neighboring species, fruit, and a Mudskipper nest social encounter (`keys 1–4` to befriend or raid).*

## How one feature works

### Progressive Vision System

* **File path:** [`phases/micro/vision_filter.gd`](phases/micro/vision_filter.gd) (shader: [`phases/micro/shaders/vision.gdshader`](phases/micro/shaders/vision.gdshader); sense definitions: [`phases/micro/micro_phase.gd`](phases/micro/micro_phase.gd))
* **Controlling class and functions:** `VisionFilter` (`CanvasLayer`), specifically `_on_stat_changed()`, `_apply()`, and `set_params()`.
* **What triggers it:** Buying or unlocking any of the five sense upgrades listed in `MicroPhase.SENSES` (`photoreceptors`, `light_spot`, `pigment_cup`, `color_opsins`, `crystalline_lens`) increases the `&"vision"` stat, causing `EventBus.stat_changed` to fire.
* **How it works:**
  1. On `_ready()`, `VisionFilter` creates a full-screen `ColorRect` assigned a `ShaderMaterial` using `vision.gdshader` and connects `EventBus.stat_changed` to `_on_stat_changed()`.
  2. When `&"vision"` changes, `_on_stat_changed()` computes the clamped integer target (`0` to `MAX_LEVEL = 5`) via `level()` and launches a `3.0`-second `Tween` (`EASE_TIME = 3.0`, `Tween.TRANS_SINE`) updating `shown`.
  3. On every tween step, `_apply()` calls `set_params()`, which linearly/exponentially interpolates shader uniforms (`block`, `shades`, `color_steps`, `saturation`, `contrast`, `brightness`, `dither`, `blackout`, `strength`) between consecutive entries in the `LEVELS` lookup table. Once `shown >= MAX_LEVEL - 0.001`, `_rect.visible` is set to `false` so the scene renders without post-processing overhead.
* **What the player sees:** At level `0`, the screen is blacked out (`blackout = 1.0`). Unlocking `photoreceptors` clears the blackout into coarse 2-shade grayscale blocks (`shades = 2.0`, `saturation = 0.0`, `dither = 1.0`). Subsequent upgrades (`light_spot`, `pigment_cup`) sharpen resolution and gray steps, `color_opsins` introduces color (`saturation = 0.75`), and `crystalline_lens` fades the filter completely out to crisp full-color vision.
* **Predicted effect of one specific change:** Changing `EASE_TIME` from `3.0` to `0.0` in `phases/micro/vision_filter.gd` would eliminate the 3-second sine transition tween when unlocking a sense upgrade, causing the viewport resolution, brightness, and color palette to snap abruptly to the next tier instead of smoothly focusing in.

## Semester 2 roadmap

| Feature | Description | Priority |
| :--- | :--- | :--- |
| Creature stage balance & bug fixing | Calibrate biomass, DNA, combat damage, and species spawn curves using `tools/pacing/creature_pacing_sim.gd` and resolve remaining alpha interaction bugs in `phases/creature/creature_phase.gd`. | High |
| Tribe stage (`&"tribe"`) prototype | Create the next playable phase referenced by `content/global/phases/creature.tres`, adding early tool use, pack/tribe settlements, and heritage carryover from the Creature stage. | High |
| WebGL Depth of Field optimization | Optimize `phases/creature/land_dof.gd` for desktop browsers and add an automatic FPS fallback prompt when browser frame rates drop below target thresholds. | Medium |
| Automated headless test CI | Set up a Godot headless runner in CI to execute all 48 test suites in `tests/` automatically on every commit and catch parser or regression issues early. | Medium |
| Mobile & touch controls | Add virtual joystick / touch-drag steering, scalable HUD layouts, and responsive panels so both Micro and Creature stages are playable on phones and tablets. | Low |

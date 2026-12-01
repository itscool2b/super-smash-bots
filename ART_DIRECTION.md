# Super Smash Bots: Art Direction (style bible)

This document is the target for the art and animation overhaul. Every piece of art, animation and VFX must follow it. When something here conflicts with code, the code changes, or this document changes first, on purpose.

**Hard constraints:**
- Godot 4.7, GDScript only, Compatibility renderer (WebGL 2), single-threaded web export, 60 fps.
- Nothing is loaded from `assets/reference/`. Those images are third-party study material and are never shipped or imported.
- Mascots are built from the official mascot designs (`assets/logos/`, `assets/logos/SOURCES.md`) as original puppets. They are never flat logos.

---

## 1. The look in one line

**Bold, ink-outlined, cel-shaded 2D cutout puppets** on deep, layered, moving stages. Fighters are always the sharpest and highest-contrast thing on screen.

The game borrows Smash Ultimate's *visual language*:
- big readable silhouettes;
- one shared lighting setup for the whole roster;
- heavy italic percents;
- slam-in stings;
- hit-stop and impact flashes;
- port-colored KO blasts.

It ships that language as a 2D game. Each fighter is a cutout puppet: Node2D bone chains carrying Polygon2D parts, AnimationPlayer clips, an AnimationTree state machine, and procedural squash and stretch on the root. This is the Brawlhalla / All-Star Brawl technical path.

Pillars:
1. **Silhouette first.** Every pose must read as a solid black shape at 40 px tall.
2. **Every hit has a beat.** Each attack goes anticipation → contact (with an impact frame and hit-stop) → follow-through. Nothing teleports.
3. **The world breathes.** Every stage layer moves a little, every light pulses a little, and something is always drifting.
4. **One light, one ink.** All fighters share the same key light, ink color and line weights, and each stage supplies the rim light.

---

## 2. Palette

### 2.1 Global

| Token | Hex | Use |
|---|---|---|
| Ink | `#15121c` | All outlines, pupils, bow tie and other "black" parts. Near-black with a violet bias, never pure `#000`. |
| Paper | `#fbf8f2` | Whites: smear cores, highlights, Nous Girl's skin base, UI text on color. |
| UI ink / BG / Surface | `#06080f` / `#0a0f1d` / `#111827` | Existing UI design-system tokens (`ui_util.gd`), unchanged. |
| Gold | `#ffc83d` | Winner, 1st place, GAME! accents, Hermes' talaria. |
| Danger red | `#ff4757` | P1 and the "danger" end of the percent ramp. |

**Port colors.** Each slot has a color. The nameplate, the floating tag, the KO blast line and the launch-trail tint all use it.

| Port | Hex | Note |
|---|---|---|
| P1 (human) | `#ff4757` | red |
| P2 | `#3d8bff` | blue |
| P3 | `#ffc83d` | yellow |
| P4 | `#34d17a` | green |
| P5 | `#b46bff` | violet |

The CPU chip stays slate (`#7f8aa3`). The port color sits beside it, not instead of it.

**Percent ramp (HUD).** The color steps through these stops:

| Percent | Color |
|---|---|
| 0% | `#f4f6fb` |
| 40% | `#ffe66b` |
| 80% | `#ffb13d` |
| 120% | `#ff6b3d` |
| 160% | `#ff3048` |
| 220%+ | `#b0122a` |

### 2.2 Mascot palettes (three cel tones + accent)

Shadow tones are hue-shifted toward violet, never darkened toward gray. The highlight is the base shifted 25% toward warm paper.

| Mascot | Base | Shadow | Highlight | Detail / accent |
|---|---|---|---|---|
| Claw'd | clay `#d97757` | `#a9513a` | `#f0a07f` | eyes Ink, VFX cream `#f6e7d8` |
| OpenAI Dot | yolk `#f5c518` | `#cf8f12` | `#ffe680` | glasses and bow tie Ink, bow sheen `#3a3846`, VFX periwinkle `#8fa3ff` |
| Grok Bot | steel `#8b8f97` | `#5b5e69` | `#c9ccd3` | eyes Ink, VFX cyan `#7df9ff`, spicy orange `#ff7a2f` |
| Nous Girl | skin `#fbefe6`, hair `#1b1826`, dress `#232036` | skin `#e8c3b5`, hair `#0f0d16`, dress `#16141f` | hair sheen `#4a4372`, skin `#ffffff` | headband `#fbf8f2`, ribbon violet `#7b5cff`, talaria gold `#ffd166` |
| Jollybot | fur cream `#ecd9c2`, face `#f7dcc8` | fur `#c9ad90`, face `#e6bfa6` | fur `#fbf1e4` | cheeks `#f29a9a`, headphones `#1f2026`, VFX Meta blue `#0082fb` / `#7fbfff` |

### 2.3 Stage palettes

| Stage | Sky / BG | Mid | Platform | Key | Rim (fighter rim light) |
|---|---|---|---|---|---|
| Rack 42 | `#060a16` → `#0d1830` | rack steel `#1a2238`, LED cyan `#3dd6ff`, LED amber `#ffb13d` | gunmetal `#2a3148` top `#3a4462` | cool white | cyan `#6fe3ff` from screen-right |
| Latent Space | `#0b0620` → `#1b0f3d` → teal haze `#0f3a46` | cluster magenta `#ff5fd2`, violet `#8d6bff`, teal `#3df2d0` | obsidian glass `#1d1538` seams `#b48bff` | lavender | magenta `#ff7be5` from screen-left |
| Context Window | `#120e0a` → `#211a12` (warm IDE dark) | text gray `#3a342c`, caret gold `#ffc83d`, window chrome `#2b2620` | slab `#2e2822` top `#463d33` | warm white | gold `#ffd27a` from screen-right |

---

## 3. Line weight

All widths are in **world pixels**. The battle camera runs at 0.42–0.95 zoom, so a 4 px line reads as 2–3.5 screen px. Menus render puppets 2.5–4× larger, and the puppet builder takes an `ink` scale so large renders keep proportional lines.

| Line | Width | Rule |
|---|---|---|
| Fighter outer silhouette | **4.0** | One continuous ink shape behind the whole puppet: every part's polygon grown by 4 with round joins. It never breaks, even when limbs overlap. |
| Interior part lines | **2.25** | Each part's own outline. Where a part overlaps another, this line separates them, which is the cutout look. |
| Face lines (mouths, brows, glasses rims) | 2.0 | Glasses rims on Dot are 3.0. They are a silhouette feature. |
| Smears and sparks | 3.0 outer ink | Brawlhalla-style ink edge on the outer rim of smears. Sparks have no ink, only a white core. |
| Stage foreground (platforms) | 4.0 | Matches the fighters, so the play plane reads as one world. |
| Stage midground | 0–1.5 | Thin or no lines, lower contrast. |
| Stage background | none | Shapes only, atmospheric fade. |

Pixel exception: Claw'd's grid keeps square corners (miter joins) on both outlines. Every other mascot uses round joins.

---

## 4. Lighting rules

1. **Key light** comes from directly above, shared by everyone. The bands are baked into each part's geometry, so a light from straight above is the one that stays correct when a fighter turns around (only gloss spots mirror). Which side of a fighter glows is decided in world space by the rim shader (rule 2).
   - Each round part gets a **shadow band**: a crescent on its lower side, 28–35% of the part's height.
   - Glossy parts also get a **highlight**: a small upper-left shape. Glossy parts are Grok Bot's shell, Nous Girl's hair sheen, Dot's glasses lenses and the bow-tie sheen.
   - Plush (Dot's fur, Jollybot's fur) gets a broad soft highlight band, never a gloss spot.
   - Bands are hard-edged cels, so each part has exactly three tones: shadow, base, highlight.
2. **Rim light** is driven by the stage: a color plus a world-space direction.
   - It is a shader: `assets/shaders/puppet.gdshader`. Each part carries baked rim crescents on its left and right edges, and each crescent stores which way it faces.
   - Every frame the shader turns that facing into world space with `MODEL_MATRIX`, so it handles bone rotation and facing flips. Only crescents facing the stage's rim light glow.
   - Result: turning around never moves the rim to the wrong side, and a tumbling fighter's rim flickers around its edge like a real back light.
3. **Ink is never lit.** Outlines and pupils ignore rim, flash and tint. The one exception is the inverted impact frame (§9.2), where ink becomes paper.
4. **Contact shadow.** Each fighter has a soft ellipse on the surface below it. It shrinks and fades with height (0 at 420 px) and is tinted by the stage's darkest tone.
5. **Atmospheric perspective.** Background layers get lower saturation and contrast, and drift toward the sky color as they recede. Foreground occluders are dark, cool and soft. Fighters stay the most saturated, highest-contrast element on screen. Nothing in the background may use pure Paper or pure Ink.
6. **Stage mood lights.**
   - Each stage has two to four `PointLight2D`s: ADD blend, radial `GradientTexture2D`, no shadows, cull-masked to background layers.
   - LEDs, caret glows and light shafts are cheaper: additive sprites (`CanvasItemMaterial` ADD) or alpha polygons.
   - No `CanvasModulate` over fighters, since fighters must never be darkened.
7. **Hit flash.** The fill tints toward the flash color while the ink stays dark (see §9.2).

---

## 5. Puppet construction (shared rules)

```
Fighter (Node2D, origin = feet, z_index = slot * 40)
├─ Puppet (Node2D, origin = feet)        ← procedural squash/stretch, lean, hit-shake
│  └─ Flip (Node2D, scale.x = facing)
│     ├─ Silhouette (z -10)              ← every part's 4 px outer ink
│     ├─ bones: Node2D chains            ← animated by clips (rotation / position / scale)
│     │   └─ part: Polygon2D inner ink (2.25) + fill + shadow + highlight + rim crescents
│     ├─ Face (expression groups, toggled by code)
│     └─ Marks (AnimatedSprite2D: sweat / anger / sparkle / dizzy / "!")
├─ Smear (AnimatedSprite2D in Flip space)
├─ AnimationPlayer  (AnimationLibrary built in code, shared per mascot id)
└─ AnimationTree    (AnimationNodeStateMachine built per instance, manual process)
```

- **Parts are vector `Polygon2D`s,** generated in code from design data: circles, superellipses, rounded triangles, fur-edged blobs and pixel grids. They stay crisp at every zoom, from 0.42 in battle to 4× in menus.
  - The geometry is computed once per part. Animation only changes bone transforms, so nothing is re-triangulated per frame.
  - Shadow, highlight and rim shapes are cut with `Geometry2D.clip_polygons` and `intersect_polygons`, using a copy of the part shifted along the light direction.
  - Ink outlines come from `Geometry2D.offset_polygon`.
- **One `ShaderMaterial` per fighter,** shared by every polygon of that puppet. The polygon's role (fill / rim / ink) is encoded in its UV. `Polygon2D` only passes custom UVs to a shader when it has a texture, so every part carries a shared 1×1 white texture.
  - Uniforms: `rim_color`, `rim_dir`, `rim_strength`, `flash`, `flash_color`, `invert`, `alpha`.
  - Per-instance uniforms are not used (unavailable for `canvas_item`).
- **Plush edges.** Dot and Jollybot outlines get deterministic fur tufts: a 3–4 px zig-zag modulated by low-frequency noise, so the plush reads at a glance.
- **Draw order inside a puppet** is set by tree order. Far arm, then body, then near arm. Hair back, then body, then head, then bangs and side locks.
- **Facing flip** is `Flip.scale.x = ±1`, so the lighting survives it (see §4.2).

---

## 6. Mascot design sheets

Heights are the battle size in world px with feet at y = 0. Hurtboxes in `fighter_data.gd` are unchanged; the art is fitted to them.

### 6.1 Claw'd (Claude): "the thoughtful crab"

**Source:** `assets/logos/claude-clawd.png`.

**Grid.** The canonical 12×8 grid is kept exactly. Cell = 7 px, so 84 × 56 px.
```
..########..     row 0  shell top
..#E####E#..     row 1  eyes at col 3 and col 8
############     row 2  claws: cols 0-1 and 10-11
############     row 3
..########..     row 4
..########..     row 5  shell bottom
..#.#..#.#..     row 6  legs: cols 2, 4, 7, 9
..#.#..#.#..     row 7
```

**Parts (bones):** `body` (cols 2–9, rows 0–5) → `claw_b` / `claw_f` (2×2 each, split into top and bottom jaw halves so they can **pinch**) · `arm_b` / `arm_f` (a 1-cell bar that stretches when a claw extends) · `leg_1..4` (1×2) · `eye_l` / `eye_r` (1×1 squares).

**Pixel rules.**
- Shading is in whole cells:
  - Highlight: top row and left column.
  - Shadow: bottom row and the column away from the key light.
  - Rim: the edge column facing the rim light.
- Clip positions snap to half-cells (3.5 px) after evaluation, so motion steps like hand-made pixel animation.
- Rotation is allowed only on the whole body, for spins and tumbles. Single blocks never rotate.

**Proportions:** body 8 × 6 cells. The claws sit at shoulder height (rows 2–3). The legs are 25% of the height.

**Expressions** (all built from cells):

| Face | Eyes |
|---|---|
| idle | 1×1 squares |
| blink | 1 × 0.25 bars |
| attack | 1 × 0.6, shifted 0.25 cell forward |
| charge | glowing cream cells with a sparkle mark |
| hurt | `>` `<` chevrons from 3 sub-cells |
| dizzy | sub-cell X or spiral |
| happy | `^` `^` |
| guard | narrowed |

**Signature motion:** sideways scuttle (legs alternate on a 2-frame pixel step), claw pinch on every claw attack, "thinking" shell bob.

### 6.2 OpenAI Dot: "the professor"

**Source:** `assets/logos/openai-dot.png`. A yellow fuzzy plush triangle with round glasses and a black bow tie. **Not** the Blossom logo.

**Parts:**
- `body`: rounded triangle, 66 w × 72 h, corner radius 16, fur edge. Shadow band on the lower 30%; broad soft highlight on the upper-left face.
- `glasses`: two 3 px ink rings, r = 9.5, a bridge between them, temple stubs; lenses are paper at 18% with a diagonal glint.
- `eyes`: closed arcs (the canonical content look) inside the lenses.
- `bow`: two ink triangles and a knot, sheen highlight, just above the base.
- `hand_b` / `hand_f`: floating fuzzy mitts, r = 9, yellow, Rayman-style with no arms. They appear for every gesture and attack.
- No feet: the base is the foot.

**Proportions:** a wide triangle. The glasses sit at 42% of the height and span 55% of the width; the bow tie sits at 16% of the height.

**Expressions:**

| Face | Look |
|---|---|
| idle | closed content arcs |
| blink | lids |
| attack | open round dot pupils, brows tilted inward |
| charge | open eyes with a glasses glint sweep |
| hurt | squeezed `> <` |
| dizzy | spiral pupils, glasses askew (rotated 12°) |
| happy | `^ ^` and a bow-tie wiggle |
| guard | half-open eyes |

**Signature motion:**
- Hop-waddle locomotion: the body squashes and stretches on each hop.
- The glasses lag the body by two frames (follow-through).
- On `up`, the bow tie spins.
- "Scale Up" inflates the whole body to 1.45× (the biggest stretch in the game).

### 6.3 Grok Bot: "the wildcard"

**Source:** `assets/logos/grokbot-mascot-ref.png`. A round gray ball with two slanted black pill eyes. **Not** the Grok logomark.

**Parts:**
- `body`: circle r = 33. Glossy: a hard highlight ellipse at the upper-left and a crisp shadow crescent at the lower-right.
- `eye_l` / `eye_r`: ink capsules 7 × 17, tilted 52°, set high and toward the facing side (as in the reference).
- `hand_b` / `hand_f`: floating steel mitts, r = 10, glossy. They become fists for Hot Take.
- `jet`: a thruster flame, polygon plus particles, used only during Rocket Mode and Trending Rush.

**Proportions:** a perfect circle. The eyes sit in the upper-right quadrant, 38% apart.

**Expressions** (by pill shape):

| Face | Pills |
|---|---|
| idle | slanted pills |
| blink | thin slanted lines |
| attack | pills tilt 15° more, angry |
| charge | pills glow spicy orange at the core |
| hurt | squashed into short dashes |
| dizzy | rotating spirals |
| happy | upside-down U arcs |
| guard | pills narrowed and level |

**Signature motion:**
- Bouncy roll-run: the body rotates with travel distance. The face is counter-rotated so the eyes stay readable, and only a seam line shows the spin.
- Heavy landings (biggest land squash).
- Everything overshoots.

### 6.4 Nous Girl (Hermes): "the messenger"

**Source:** `assets/logos/hermes.png` / `hermes.svg`, the Nous Research mascot. A manga girl: black blunt-cut bob, white headband, big eyes, pale skin. Rendered as a chibi fighter in the same ink style.

**Parts (back to front):**
- `hair_back`: long bob behind the body, split into 2 locks with spring follow-through.
- `arm_b` (upper and lower) and `leg_b` (thigh and shin).
- `torso` (dark dress top with a paper sailor-style trim), `skirt` (A-line, swings).
- `leg_f`, then `head` (face), then the face features.
- `bangs` (jagged blunt fringe, 5 points like the reference), `lock_l` / `lock_r` (side locks, springs), `headband` (paper arc).
- `arm_f` (upper, lower, hand).
- `talaria` (gold wings at each ankle, flap during jumps and Talaria Flight).
- `staff`: the caduceus. A gold rod with two coiled ribbons and wings, visible only during staff moves.

**Proportions:** 88 px tall. The head with hair is 40 px (45%), the torso 20 px, the legs 24 px. The eyes are big, 12 px tall with two paper catch-lights each.

**Expressions** (full manga set):

| Face | Look |
|---|---|
| idle | half-lidded cool gaze, as in the reference |
| blink | lash line |
| attack | sharp eyes, small fang mouth |
| charge | eyes shine, sparkle mark |
| hurt | `> <` with a sweat-drop mark |
| dizzy | swirl eyes and a mouth squiggle |
| happy | closed `^ ^` with blush lines |
| guard | narrowed eyes, tight mouth |

**Manga marks** are AnimatedSprite2D overlays:
- sweat drop: on hurt, and when helpless;
- anger cross: on a charge or a heavy hit landed;
- sparkles: on victory and happy;
- `!` burst: when hit by a strong hit, KB > 120;
- dizzy birds: on shield break.

**Signature motion:**
- The fastest gait: a skating run with the hair streaming back.
- Every stop shows follow-through in the hair and skirt: the springs settle over 10–14 frames.
- Three jumps: a front flip on the 2nd jump and a wing burst on the 3rd.

### 6.5 Jollybot (Muse): "the creative plush"

**Source:** `assets/logos/muse-jollybot.jpg` / `muse-jollybot-avatar.png`. A cream fuzzy plush with a peach face panel, black dot eyes, rosy cheeks, a small smile and big black headphones. **Not** the three-line M.

**Parts:**
- `body`: a bean, a superellipse with a domed top. 70 w × 82 h, fur edge.
- `face`: a peach rounded-rect panel, 44 × 32, inset in the upper body. No fur, a soft glow highlight at the top.
- Face features: `eye_l` / `eye_r` (dots r = 3.4), `cheek_l` / `cheek_r` (soft pink ovals, 60% alpha), `mouth` (2 px smile arc).
- `phones`: an ink band over the dome and 2 cups (14 × 20, glossy highlight) at head height. They pulse with music moves.
- `arm_b` / `arm_f`: fuzzy sausages from the sides, pivot at the shoulder, 30 px long. They wave, paint and conduct.
- `foot_b` / `foot_f`: fur bumps at the base that peek out when walking.
- `brush`: a paintbrush prop (Brushstroke and the victory paint).

**Proportions:** the face panel sits at 55–80% of the height. The cups are centered on the panel's top corners. The arms hang to 35% of the height.

**Expressions:**

| Face | Look |
|---|---|
| idle | dot eyes, small smile |
| blink | short lines |
| attack | determined: dots become short vertical ovals, flat mouth |
| charge | eyes shine and music notes orbit |
| hurt | `> <` and a wavy mouth |
| dizzy | spirals |
| happy | `^ ^`, wide smile, bigger cheeks |
| guard | squint, tight mouth |

**Signature motion:**
- A waddle-bounce. The fur body jiggles: a secondary spring on body scale, 6-frame settle.
- The headphones bob a frame behind the head.
- Arms conduct to an implied beat in idle (every 48 frames).

---

## 7. Animation system

- **Clips are built in code** (`scripts/puppet_anims.gd`) from compact pose tables.
  - A pose maps a bone to rotation, position and scale. A clip is a list of (frame, pose, ease) keys.
  - Attack clips are **generated from each move's frame data** in `fighter_data.gd`:
    - **Anticipation** = frames `[0, s)`.
    - **Contact** = the active window `[s, e]`. The striking part is placed at the hitbox position for the whole window, so the art always matches the hitbox.
    - **Follow-through** = `(e, len)`: an overshoot in the first third, then settle.
  - Clip length always equals `move.len / 60` s.
- **AnimationTree** with an `AnimationNodeStateMachine`, one per instance (node resources are never shared), in `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL`.
  - `Fighter.tick()` calls `advance(1/60)` exactly once per simulation tick. The tree never advances during hit-lag, which is what makes the hit-stop *visible*: both bodies freeze mid-contact.
  - Locomotion transitions (idle ↔ run, run → jump, fall → land, land → idle) cross-fade over 4–6 frames. Attacks, hurt and dodges start immediately (0 frames), as in fighting games.
- **Animation is display-only.** Combat reads frame counters and positions, never animation state. The determinism test (`--animtest`) proves this: the simulation hash is identical with puppets on and off.
- **Procedural layer,** applied after each advance:
  - **Root squash and stretch.** Takeoff stretch is 0.84 × 1.2, landing squash 1.28 × 0.74; both settle back to 1:1 over 8 frames. Air stretch follows vertical speed.
  - **Lean.** 0.1 rad × horizontal speed / top speed.
  - **Tumble spin.** During launch, scaled by knockback speed.
  - **Hit-stop shake.** ±3 px horizontal and ±1.5 px vertical jitter on the victim's Puppet node, never its position.
  - **Secondary springs.** Hair, skirt, glasses, headphones, fur jiggle. Damped springs driven by root acceleration.
  - **Blink** every 2.4–4.2 s (seeded per slot). **Look-at:** pupils shift up to 1.5 px toward the nearest rival.

### 7.1 Timing conventions

- Every attack has ≥ 2 anticipation frames, even a 2-frame-startup jab, through a pre-pose on the first frame.
- Contact poses hold for the full active window. The smear covers the window, then fades over 2 frames.
- Follow-through overshoots by 8–15% (rotation) or 3–6 px (translation), for 2–4 frames.
- Loops always come back to the exact start pose; the first and last keys are identical.

---

## 8. Animation list per fighter

Frame counts are at 60 fps. **A** = anticipation, **C** = contact / active, **F** = follow-through and recovery, all with inclusive frame ranges.

### 8.1 Common clips

Every mascot has these clips; timings are shared and the poses are per mascot.

| Clip | Frames | Loop | Beats |
|---|---|---|---|
| `idle` | 72 | yes | Breathe: body up 1.5 px, 0.98 → 1.02 squash. Hands and arms drift on an offset phase. A blink is layered on top. |
| `run` | Claw'd 16, Dot 20, Grok 18, Hermes 20, Jolly 24 | yes | Contacts on 0 and half-cycle, passing poses between. A dust kick on each contact. |
| `jump` | 10 | hold last | Stretch launch on 0–3, rise pose (tucked limbs) from 4. |
| `airjump` | 18 | no | Front flip (Hermes, Claw'd), body spin (Dot, Grok), arm flap (Jolly). A ring puff on frame 0. |
| `fall` | 16 | yes | Limbs up, a slight flutter. Hair and fur trail upward. |
| `land` | 6 | no | Squash on 0–2 (root squash plus a knee bend), recover on 3–5. Dust on 0. |
| `shield` | 24 | yes | A braced pose: hands or claws forward and a guard face. The bubble pulses with HP. |
| `roll` | 26 | no | 0–2 crouch, 3–17 tuck-roll (invulnerable, alpha 0.6), 18–25 stand. |
| `spotdodge` | 22 | no | 0–1 crouch, 2–16 sidestep-blur (alpha 0.6), 17–21 settle. |
| `airdodge` | 30 | no | 0–1 tuck, 2–20 spin-blur (alpha 0.6), 21–29 open up. |
| `hurt` | 18 | no | Hitstun with knockback < 60. 0–3 recoil, the head snaps back with a hurt face. 4–17 recover. |
| `tumble` | 16 | yes | Hitstun with knockback ≥ 60. Limbs flail. Root spin is procedural. Hurt, then dizzy face. |
| `helpless` | 24 | yes | Limp fall, dizzy face, sweat drop. |
| `dizzy` | 30 | yes | Shield break: sway, dizzy birds overhead. |
| `revive` | 40 | yes | Standing on the revival platform, idle-happy. |
| `intro` | 48 | no | Match start and VS splash. Mascot-specific entrance (§8.7). |
| `victory` | 90 then a held pose | hold | Results winner pose (§8.7). |
| `clap` | 32 | yes | Results losers. |

### 8.2 Claw'd

| Move | Frames | A | C | F | Pose and smear |
|---|---|---|---|---|---|
| jab · Gentle Correction | 16 | 0–2 | 3–5 | 6–15 | Front claw pinch-jab. Body shifts back 1 cell, then forward. Thrust smear. |
| side · Artifact Swipe | 30 | 0–6 | 7–10 | 11–29 | Claws cocked back 2 cells, then a full sideways swipe holding an artifact panel. Arc smear. |
| up · Context Window | 32 | 0–5 | 6–12 | 13–31 | Crouch 1 cell, claws thrust overhead and a window frame pops. Uppercut smear. |
| down · Constitutional Sweep | 28 | 0–5 | 6–9 | 10–27 | Low crouch, both claws scissor out to both sides. Two low arc smears. |
| nair · Crab Spin | 26 | 0–4 | 5–14 | 15–25 | Tuck, two 360° body spins with claws out. Spin smear. |
| down_air · Footnote | 34 | 0–8 | 9–13 | 14–33 | Tuck up, all four legs stomp down. Stomp smear. Landing lag 12. |
| special_n · Extended Thinking | 34 + hold | 0–7 | release 9 | 10–33 | Claws together, a thought bubble grows while held (frozen pose with a vibrate). Then a throw. |
| special_s · Artifact | 36 | 0–11 | release 12 | 13–35 | Wind back, fling the artifact page. |
| special_u · Sparkle Ascent | 46 | 0–5 | 6–27 rise; 28–32 finisher | 33–45 | Crouch, spinning ascent with a sparkle trail, a claws-up burst, then helpless. |
| special_d · Polite Refusal | 44 | 0–4 | counter 5–26 | 27–43 | Claws crossed in a "no" X. A shimmer while active. On success: the `counter_hit` riposte pinch, 17 frames. |

### 8.3 OpenAI Dot

| Move | Frames | A | C | F | Pose and smear |
|---|---|---|---|---|---|
| jab · Ping | 16 | 0–2 | 3–5 | 6–15 | Front mitt pokes. The body leans 8°. Thrust smear. |
| side · Autocomplete | 32 | 0–7 | 8–12 | 13–31 | The body squashes back, then **stretches** forward 1.35× with both mitts leading. Thrust smear. |
| up · Scale Up | 34 | 0–6 | 7–13 | 14–33 | Crouch squash 1.2 × 0.8, then **inflates** to 1.45×, bow tie spinning. Uppercut smear. |
| down · Token Drop | 30 | 0–7 | 8–11 | 12–29 | Mini-hop, then a flat belly slam forward. Ground ring. |
| nair · Halo | 26 | 0–4 | 5–14 | 15–25 | Mitts orbit the body (a halo ring). Spin smear. |
| down_air · Weight Decay | 34 | 0–8 | 9–13 | 14–33 | Flips point-down and drops tip-first. Stomp smear. |
| special_n · Voice Mode | 34 | 0–11 | release 12 | 13–33 | Mitts cupped at the "mouth", then a wave push. |
| special_s · Image Gen | 40 | 0–13 | release 14 | 15–39 | Mitts frame a picture (finger-frame), then toss it overhead. |
| special_u · Ascend | 30 | 0–13 (vanish) | warp 14; hit 14–17 | 18–29 | Glasses glint, the body thins to a line and vanishes. It pops back with an inflate overshoot. |
| special_d · Deep Research | 34 | 0–9 | release 10 | 11–33 | Glasses push-up, plants a research orb. |

### 8.4 Grok Bot

| Move | Frames | A | C | F | Pose and smear |
|---|---|---|---|---|---|
| jab · Snark | 18 | 0–2 | 3–5 | 6–17 | Mitt flick. Thrust smear. |
| side · Hot Take | 40 | 0–11 | 12–15 | 16–39 | Long wind-up: the body coils back 25°. A **huge** fist punch, a fire-tinted arc smear, 6 frames of overshoot. |
| up · Ratio | 36 | 0–6 | 7–12 | 13–35 | Crouch, then an uppercut with the body stretched. Uppercut smear. |
| down · Doomscroll | 30 | 0–6 | 7–10 | 11–29 | A spinning sweep with mitts out on both sides. Two low arcs. |
| nair · Spin Cycle | 28 | 0–5 | 6–15 | 16–27 | Ball spin (the seam shows rotation). Spin smear. |
| down_air · Spike Take | 40 | 0–9 | 10–14 | 15–39 | Ball rises, then a double-fist hammer down. Stomp smear. |
| special_n · Spicy Mode | 40 | 0–7 | 8–28 stream | 29–39 | Mitts forward, eyes glow orange, a flame stream. |
| special_s · Trending Rush | 44 | 0–7 | 8–24 dash | 25–43 | Rolls into a fireball dash. Afterimages and a jet flame. |
| special_u · Rocket Mode | 46 | 0–7 | 8–27 | 28–45 | The thruster ignites under the body, then a rocket ascent with a smoke trail. Helpless after. |
| special_d · Unhinged Slam | 40 | 0–9 | dive 10–13; shock 14–19 | 20–39 | Hop up, cannonball dive (the pose holds while falling), impact squash, shockwave. |

### 8.5 Nous Girl (Hermes)

| Move | Frames | A | C | F | Pose and smear |
|---|---|---|---|---|---|
| jab · Quick Message | 14 | 0–1 | 2–4 | 5–13 | Palm strike. The hair whips forward on F. Thrust smear. |
| side · Caduceus Swing | 28 | 0–5 | 6–10 | 11–27 | The staff appears, wind-up over the shoulder, a full horizontal swing. Arc smear in gold. |
| up · Wing Flick | 28 | 0–4 | 5–10 | 11–27 | A back-flip kick with the talaria flaring. Uppercut smear. |
| down · Heel Strike | 24 | 0–4 | 5–8 | 9–23 | Split kick to both sides, skirt flare. Two low arcs. |
| nair · Featherspin | 24 | 0–3 | 4–12 | 13–23 | Spin with the hair and skirt flared out (springs max out). Spin smear. |
| down_air · Talaria Stomp | 32 | 0–7 | 8–12 | 13–31 | Knees up, then both heels stomp down, wings flaring. Stomp smear. |
| special_n · Function Call | 30 | 0–9 | release 10 | 11–29 | `{ }` brackets thrown sidearm. |
| special_s · Express Delivery | 38 | 0–5 | 6–18 dash | 19–37 | A low dash, leaning 30°, hair streaming. Afterimages. |
| special_u · Talaria Flight | 42 | 0–4 | 5–30 | 31–41 | Wings burst at the ankles, a rising flight pose. Then helpless. |
| special_d · Open Weights | 36 | 0–9 | release 10 | 11–35 | Lifts a "1T" weight overhead and drops it. |

### 8.6 Jollybot (Muse)

| Move | Frames | A | C | F | Pose and smear |
|---|---|---|---|---|---|
| jab · Staccato | 16 | 0–2 | 3–5 | 6–15 | Arm bop. Thrust smear. |
| side · Brushstroke | 34 | 0–7 | 8–13 | 14–33 | The brush appears, a big painterly swipe. Paint-blue arc smear. |
| up · Crescendo | 32 | 0–5 | 6–12 | 13–31 | Arms conduct upward, notes burst. Uppercut smear. |
| down · Bass Drop | 30 | 0–7 | 8–11 | 12–29 | Squat, the headphones *thump*. Two low arcs and a ring. |
| nair · Pirouette | 26 | 0–4 | 5–14 | 15–25 | Arms out, body spin. Spin smear. |
| down_air · Downbeat | 34 | 0–8 | 9–13 | 14–33 | Arms up, a stomp down on the beat. Stomp smear. |
| special_n · Inspiration | 34 | 0–9 | 10–22 notes | 23–33 | Conducts: an arm flick for each note. |
| special_s · Glissando | 40 | 0–5 | 6–22 slide | 23–39 | A belly slide forward, arms back. |
| special_u · Encore | 46 | 0–5 | 6–40 | 41–45 | Arms flap upward, rising. Then helpless. |
| special_d · Writer's Block | 30 | 0–9 | release 10 | 11–29 | Pushes a block into place with both arms. |

### 8.7 Intro and victory

| Mascot | `intro` (48 f) | `victory` (90 f, then held) |
|---|---|---|
| Claw'd | Drops from above onto the platform (a pixel step on each frame), clicks both claws. | Scuttles a circle, raises both claws: "^ ^". |
| Dot | Pops out of a sparkle, pushes up its glasses with a glint. | Bow-tie spin, a hop, then a professor pose with one mitt raised and a glint. |
| Grok Bot | Rolls in fast, skids, eyes flick to angry. | A bounce-bounce, then a smug fist pump with tilted pills. |
| Nous Girl | Lands on her talaria, flips her hair (spring burst). | Spin, then a peace sign with sparkles, hair settling. |
| Jollybot | Waddles in, puts its headphones on. | Paints a heart in the air with the brush, a happy bounce. |

---

## 9. VFX list

All particles are `CPUParticles2D`, the web-safe choice. Baked overlay frames are `AnimatedSprite2D`, from PNGs that `tools/bake_fx.gd` generates (vector-drawn, anti-aliased, committed under `assets/fx/`). Budget: at most 700 live particles; one-shot emitters are pooled and restarted, never created per hit.

| # | Effect | Trigger | Build | Timing |
|---|---|---|---|---|
| 1 | **Hit spark** | Every damaging hit | Pieces: <ul><li>An `AnimatedSprite2D` 6-frame star burst: white core, attacker-accent edge, random rotation, scaled 0.6–1.6 by knockback.</li><li>A shard burst: 6–14 particles, 260–620 px/s, damping 900, shrinking, ramp white → accent → transparent.</li><li>2–6 speed lines.</li></ul> | 10 frames |
| 2 | **Impact flash and hit-stop** | Every hit | The victim fill goes full white for the first 2 hit-lag frames (ink stays), then the flash decays over 6 frames. The attacker flashes 0.35 for 1 frame. Both freeze for hit-lag (`d·0.35+3` frames) while the victim jitters. KB ≥ 120 adds a screen flash (white, 18% → 0 over 6 frames) and radial impact lines. KB ≥ 160 (KO strength) adds the **inverted impact frame**: 3 frames of a dark screen veil, the victim drawn as a paper silhouette (`invert`), a white shock ring. | 2–3 frames |
| 3 | **Launch smoke trail** | Hitstun with launch speed > 500 px/s | Puffs every 2 frames: soft circle, 6 → 24 px, port-tinted, then gray. Above 900 px/s, a `Line2D` ribbon behind the body (14 points, width 18 → 0, port color → transparent): the "launch trail". | while launched |
| 4 | **Smear overlay** | The active window of every melee move | `AnimatedSprite2D`, 4 frames per type (`arc`, `thrust`, `uppercut`, `spin`, `stomp`, `low`), mapped across the active window and placed and rotated on the hitbox. Pieces: <ul><li>A white core.</li><li>An accent body: gold for the staff, paint-blue for the brush, spicy orange for Hot Take.</li><li>A 3 px ink rim on the outer edge.</li></ul> | the active window + 2 frames of fade |
| 5 | **KO blast** | Blast-zone exit | A port-colored blast line from the exit point toward the stage center (wedge plus white core, 1.1 s). A 40-spark burst, a white shock ring, camera trauma 0.85, and a **KO zoom**: the camera punches 8% toward the blast for 12 frames, then settles. | 1.1 s |
| 6 | **Screen-KO sting** | Every KO off the top, except a fighter's last stock (eliminations get a banner; the deciding KO gets the slow-mo zoom) | The victim's puppet (a fresh instance, 5×) slams onto the "glass" in the KO face. Ink crack lines radiate from the contact point. It hangs 0.35 s, then slides down and off. The HUD stays visible above it. | 1.2 s |
| 7 | **Dust** | Jump, land, run steps, skid, wall bounce | Pieces: <ul><li>Radial puffs: soft circle, warm gray, 4–10 per event.</li><li>A ground ring for heavy landings.</li><li>A wall-bounce star.</li></ul> | 0.4 s |
| 8 | **Shield break** | Shield HP ≤ 0 | The bubble shatters into 14 port-colored glass shards (triangle texture, spin, gravity), a white ring, a "SHIELD BREAK!" pop and dizzy birds over the head. | 0.8 s + dizzy |
| 9 | **Shield** | Shielding | A translucent port-colored bubble with a paper rim arc and a highlight, sized by HP. It ripples on each blocked hit. | live |
| 10 | **Charge** | Charge moves | A pulsing accent glow, inward-spiraling particles and the charge-face shake. | live |
| 11 | **Counter** | A Polite Refusal success | A white ring flash, the "REFUSED!" pop and hit-stop on both. | 14 frames |
| 12 | **Teleport** | Dot's Ascend | A glint star, a thin-line vanish and a pop-in ring. | 14 frames |

---

## 10. Camera

- **Framing:** fits the fighters (not the whole stage) with ~165 px side and ~225 px head margins, zoom 0.5–1.5. When everyone fits with room to spare, the play plane sits just above the HUD and the spare room goes to the sky.
- **Damping:** the follow is a critically damped spring (ω = 6 for position, 5 for zoom), so big moves *settle* instead of lerping.
- **Trauma shake:**
  - Trauma rises with hits (`kb/220`, capped at 0.6 per hit) and KOs (0.85), and decays at 1.6/s.
  - Offset = 26 px × trauma² × noise. Rotation = 1.2° × trauma² × noise (the HUD is on a separate CanvasLayer, so it never shakes).
- **KO zoom:** a 12-frame punch toward the blast point, then the damped settle.
- **Final KO:** a 0.2× slow-mo zoom on the final KO (existing), then the GAME! sting.

---

## 11. Stage plans

Every stage is built from `Parallax2D` layers in the world canvas, one per depth (`scroll_scale`). `Parallax2D` follows the camera's position but ignores its zoom, so each layer's `Depth` child is rescaled every frame to the zoom that depth would see (`1 / (1 + s(1/z - 1))`). Distant layers therefore zoom less than the world, like a camera dolly. Layers are authored wide enough that no repeat is needed. The stage geometry (collision) is unchanged. Only the dressing changes.

### 11.1 Rack 42 (data center)

| Layer | scroll | Content | Motion |
|---|---|---|---|
| L0 sky | fixed | A vertical gradient from `#060a16` to `#0d1830`, a cold-aisle haze band | Slow haze drift |
| L1 far | 0.12 | Receding rack-aisle silhouettes, rows of tiny LEDs | LEDs twinkle (additive dots) |
| L2 mid | 0.3 | Rack rows with LED columns, overhead cable trays, a **ceiling fan array** (4 fans), cold-light shafts | Fans spin; LED columns run patterns; light shafts breathe |
| L3 crowd | 0.5 | **Server-bot spectators** on a catwalk (monitor heads on legs) | They bob and their screens flicker. On a KO they jump (crowd reaction) |
| L4 near | 0.75 | Near rack sides with swaying patch cables | Cables sway (sine) |
| L5 stage | 1.0 | Rack 42: a server-chassis lid platform with vents, status LEDs and a front ticker reading "RACK 42 // TEMP 42C". Soft platforms are pulled-out server sleds with glowing rails. | The ticker scrolls; vent glow pulses |
| L6 front | 1.25 | Dark rack-edge occluders at the screen edges, bokeh LED dots | Bokeh drift |

- **Lights:** two cyan PointLight2D pools on the mid racks (energy pulsing 0.7–1.0), one amber light that pulses rarely (an "alert"). The rim is cyan from the right.
- **Particles:** dust motes in the light shafts (slow drift up), occasional cable sparks (8-particle burst every 6–10 s).

### 11.2 Latent Space

| Layer | scroll | Content | Motion |
|---|---|---|---|
| L0 sky | fixed | Nebula gradient (deep violet, magenta haze, teal low) | Slow color breathing |
| L1 stars | 0.06 | A twinkling star field | Twinkle |
| L2 far | 0.18 | **Drifting embedding clusters**: 3 point clouds, 40 dots each, in magenta, violet and teal | Each orbits its center slowly; attention lines flicker between nearby dots |
| L3 mid | 0.4 | A perspective lattice grid floor receding below the stage, and floating vector arrows | The grid scrolls toward the camera; the arrows drift |
| L4 stage | 1.0 | An obsidian glass slab with glowing seams, crystalline underside shards. Soft platforms are floating crystal shards. | Seams pulse; the underside shards bob 3 px (visual only, below the collision line) |
| L5 front | 1.3 | Large blurred motes | Drift |

- **Lights:** a magenta PointLight2D on the left cluster and a teal one under the stage, both slow-pulsing. The rim is magenta from the left.
- **Particles:** "latent dots" rising slowly, plus a comet streak every 8–12 s.

### 11.3 Context Window

| Layer | scroll | Content | Motion |
|---|---|---|---|
| L0 sky | fixed | A warm dark IDE gradient | (none) |
| L1 far | 0.1 | Giant faded text-line blocks: "the context" | They scroll upward slowly, like a document being read |
| L2 mid | 0.3 | Floating window panes and chat bubbles with title-bar dots, a giant **blinking caret** column and a context meter ("128K") | Panes drift; the caret blinks every 530 ms; new lines "type" into a pane |
| L3 near | 0.6 | Floating token chips | Drift up and fade |
| L4 stage | 1.0 | The Final-Destination-style minimal slab drawn as a text box (title-bar dots, a selection highlight on the lip) | The selection highlight sweeps; the caret blinks on the lip |
| L5 front | 1.25 | Big blurred punctuation silhouettes (`{ } ; /`) | Drift |

- **Lights:** a gold PointLight2D on the caret (pulses with the blink) and a warm fill under the stage. The rim is gold from the right.
- **Particles:** token chips rising (rounded rects with 2-letter glyphs as polygons), caret sparks when a KO happens.

---

## 12. UI motion

Typography is unchanged: Barlow Condensed ExtraBold Italic for display, Barlow for UI.

| Screen | Motion |
|---|---|
| **Title** | <ul><li>The logo slams in (scale 1.4 → 1 with back-ease, 0.35 s), then a shine sweep every 4 s.</li><li>The five mascot **puppets** rise from below, staggered by 0.08 s, play `idle` and fire a random `intro` or `victory` beat every 6–9 s.</li><li>Parallax backdrop drift, ambient particles, a pulsing "PRESS START".</li></ul> |
| **Character select** | <ul><li>Roster tiles use baked puppet portraits; hover lifts a tile (1.06, glow). Every tile shows a live portrait that blinks.</li><li>The hero pane shows the selected **puppet**, 3.4× size, playing `intro` and then `idle`. Changing the selection retriggers `intro` with a slide-in.</li><li>Stat bars ease in.</li><li>Confirming slams a READY banner across the screen (skewed band, light sweep, chevrons).</li></ul> |
| **VS splash** (new, 2.4 s, skippable) | <ul><li>Diagonal panels: the player's large on the left, four CPU panels stacked on the right, each in its port color.</li><li>Puppets in `intro` poses, names slam in.</li><li>The "VS" lockup scales from 3× to 1× with a shake and a flash.</li><li>The stage name strip slides in, then the gold-red wipe into the battle.</li></ul> |
| **In-match percents** | <ul><li>Cards in port color.</li><li>On damage, the number pops (1.35× → 1 over 0.2 s, ±3 px shake decaying) and steps along the percent ramp (§2.1).</li><li>On a KO, the card flashes the port color, the lost stock icon pops and falls, and the avatar shows the hurt face.</li></ul> |
| **GAME! sting** | <ul><li>The final KO plays 0.2× slow-mo with a zoom (1.1 s).</li><li>The screen flashes, then "GAME!" slams in letter by letter (2.4× → 1, ±4°) with ink shards and a light sweep. It holds 1.6 s, then wipes.</li></ul> |
| **Results** | <ul><li>The winner **puppet** plays `victory`, then holds its final pose, breathing, on a lit pedestal with confetti and sparkles.</li><li>The other mascots are lined up small, playing `clap`.</li><li>Placement cards slide in, then the buttons.</li></ul> |

Scene flow: Title → Character Select → Stage Select → **VS splash** → Battle → Results. Transitions use the existing diagonal wipe.

---

## 13. Performance budget (web, 60 fps)

- **Battle draw calls:** ≤ 450. Fighters ≈ 35 polygons each, stages ≤ 120, FX ≤ 80. Measure with `game_perf`.
- **Script:** ≤ 6 ms per frame, the five animation trees included.
- **Particles:** ≤ 700 live, all `CPUParticles2D`, pooled emitters. Lights: ≤ 4 `PointLight2D` per stage, no shadows.
- **Not used:** no SubViewports in battle, no `CanvasModulate`, no screen-reading shaders. Portrait SubViewports render once (`UPDATE_ONCE`) and only in menus.
- **Load:** puppet geometry and clips build in under 150 ms per mascot on desktop and are cached per id for the session. FX textures are pre-baked PNGs.

---

## 14. What each reference contributes

Study only, nothing copied or shipped.

| Reference | Taken for |
|---|---|
| Smash key art and fighter renders | Unified saturated roster, one shared key light, rim light, contact shadows, readable silhouettes (§4). |
| Smash stages (Battlefield, Final Destination, Palutena) | Deep layered parallax, a minimal slab against a living sky (Context Window), mid-ground architecture (Rack 42 aisles). |
| Smash UI (CSS, Ready banner, VS, results, HUD, damage meter) | Tile grid and hero render, slam banner motion, VS lockup, winner pose with visible losers, giant italic percents. Our own wording and type throughout. |
| Smash VFX | A bright core plus smoke for big hits, fighter-colored sprays, fire-ribbon launch trails, the screen-KO slam, the star-KO idea. |
| Brawlhalla | Outlined cutout puppets, ink-edged crescent smears, floating hands (Rayman), layered stages. The direct technical model. |
| Rivals of Aether 1 and 2 | Pixel-fighter liveliness for Claw'd, the four-up port-colored HUD, the full-screen impact flash and black/white impact frame. |
| Skullgirls | Smear overlays, anticipation and follow-through in clashes. |
| All-Star Brawl | A licensed-mascot tone on a themed 2D plane. |
| Guilty Gear Strive | Ink and cel-band discipline, and dramatic rim and dust. Its 3D renderer is not attempted. |
| Mascot stills | The canonical designs in §6. |

# Dev log

## 2026-11-30: Art and animation overhaul

Goal: replace the flat, weakly tweened look with bold, ink-outlined, cel-shaded cutout puppets, animated stages and menus, and Smash-style game feel. Combat, menus and the single-threaded web export all keep working. The style bible is `ART_DIRECTION.md`, written before any code changed.

Branch `art-overhaul`, one commit per milestone:

| Commit | What |
|---|---|
| `96da9d4` | `ART_DIRECTION.md`: palette, line weights, lighting, design sheets, animation lists from move frame data, VFX, stages, UI motion, perf budget |
| `20f0df6` | Puppet framework and all five mascot puppets driven by AnimationPlayer + AnimationTree |
| `434d750` | Baked VFX frames (`tools/bake_fx.gd` → `assets/fx/`) |
| `49f1bb8` | Fighter-framing camera (fighters ~2× bigger), damped follow, trauma shake, KO zoom; Rack 42 rebuilt as layered, animated Parallax2D art |
| `953a310` | VFX: fighter-coloured hit sparks that hold during hit-stop, impact flash and inverted impact frame, smears, launch trails, manga marks |
| `0a9bcaf` | Latent Space and Context Window rebuilt the same way |
| `84c8346` | Character select with live puppets |
| `ad62fe9` | VS splash scene before every match |
| `fb7b885` | Port-coloured HUD with puppet portraits, letter-slam GAME!, results winner pose |
| `313eb6d` | Title lineup uses the puppets |
| `d745fb2` | Animation coverage test, plus the two timing bugs it found |
| (this) | Screen-KO sting, stage select portraits, docs |

### How it is built

- **Puppets** (`scripts/puppet/`):
  - Node2D bone chains carry one `Polygon2D` per layer, and the geometry is built once:
    - outer ink at z −10;
    - inner ink, fill, shadow and highlight bands cut with `Geometry2D`;
    - feathered edges for anti-aliasing, since MSAA 2D isn't available on Compatibility.
  - One `ShaderMaterial` per fighter (`assets/shaders/puppet.gdshader`) provides:
    - a world-space rim light, which uses `MODEL_MATRIX` so it survives bone rotation and facing flips;
    - the hit flash, impact-frame silhouettes and fade.
- **Animation:**
  - Clips are built in code, and attack clips are generated from `fighter_data.gd` frame data.
  - The striking part sits on the hitbox for the whole active window.
  - A per-instance AnimationTree state machine runs in manual mode. The battle advances it once per tick, after hits resolve, and never during hit-lag.
  - A procedural layer adds root squash, flips, spins, hit shake, and hair, cloth and fur springs.
- **Animation never touches combat.** `--seed=N` with `--nopuppets` produces identical results.
- **Stages** (`scripts/stage_art.gd`):
  - One Parallax2D per depth. A `Depth` child is rescaled every frame so far layers zoom less, because Parallax2D ignores camera zoom.
  - LEDs, cable sway, light shafts, edge pulses and the lattice grid run in shaders, so they cost no per-frame CPU.
  - Mood comes from two or three `PointLight2D`s per stage, cull-masked to the backgrounds.
- **VFX** (`scripts/fx.gd`): pooled one-shot `CPUParticles2D` emitters, a baked `AnimatedSprite2D` hit spark and smears, and `Line2D` launch ribbons.
- **Menus:**
  - Live puppets on the title, character select, VS splash and results screens.
  - HUD avatars, stock pips and bubbles use puppet portraits rendered once into small SubViewports (`PuppetPortraits`).

### Tests

| Command | Checks | Last result |
|---|---|---|
| `tools/check.sh` | Reimport; prints script errors | clean |
| `tools/autotest.sh 4` | Four headless 5-CPU matches | all finish, no errors |
| `godot --headless -- --inputtest` | Scripted human-control run | passes |
| `tools/animtest.sh [seed]` | Every clip exists; attack clip lengths equal `move.len`; per-frame invariants in a real match (clips on `move_t`, frozen in hit-lag, puppet hidden only while dead, smears only in active windows); seeded combat identical with and without puppets | passes for seeds 7 and 23: ~5.6k sync, 1.2k freeze and 1.5k smear checks, 0 errors |
| `--shot=<scene>[:arg]@frames` and `--burst=N,step` | Screenshots for visual review | n/a |
| Web export | Built and played in the browser through title → select → VS → match | no console errors; the pack has no `assets/reference` files |

### Leftover risk / not done

- **Performance on real GPUs is unmeasured.**
  - This machine renders with llvmpipe (software GL): about 49 ms a frame in the Game pane and roughly 380 draw calls in battle.
  - Script cost is low: 1.3 ms a frame with puppets, 0.9 ms without (headless).
  - The cost to watch is fill rate: full-screen gradients, additive light shafts, nebula fans, and 2–3 `PointLight2D`s.
  - Profile on a low-end laptop or phone before shipping. If needed: merge stage meshes, drop a shaft or two, lower particle counts.
- **Web frame rate wasn't measured** in the embedded browser; the JS probe returned nothing there. Visual checks only.
- **Puppet portraits** are about 35 small SubViewports, rendered once. They are blank in headless runs, which is harmless.
- **Rigs:**
  - The Hermes rig is the most complex. Extreme spins can show small seams between parts.
  - Gloss highlights mirror when a fighter turns. The rim light stays world-correct.
- **Legacy code:**
  - The old image-based drawer (`scripts/mascot.gd`, `Brand.draw_*`, `FighterArt.draw_fighter`, `assets/derived/`) is no longer called.
  - It still compiles and its textures are still exported. Remove it in a cleanup pass.
- **Exit warning:** "2 ObjectDB instances leaked" appears at exit, from the static puppet and FX caches. Harmless.
- **Screen-KO sting** uses a portrait texture, not a live puppet, and only fires on KOs off the top that aren't a fighter's last stock.
- **Context Window** is the calmest of the three stages, by design ("minimal slab, living sky"). It could use more motion if playtests find it flat.

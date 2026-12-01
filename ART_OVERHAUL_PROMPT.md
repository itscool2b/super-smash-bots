# Art and animation overhaul — change of direction

This is an interruption with a change in direction. If you are mid-task, do not throw away working combat, menus, or web-export setup. Fold this in, finish or park the current step cleanly, then start the research phase below. Do not derail into a rewrite of systems that already work.

Arjun (project owner) has full legal clearance for the real mascots. Use them. LOCK IN.

The current look is too basic. Fighters, stages, and UI need to feel like a real platform fighter. Inspiration is Super Smash Bros. Ultimate’s *visual language* (silhouettes, UI, VFX, camera) translated into a 2D Godot game we can actually ship.

## Research first — no game-code changes until this is done

1. Read `assets/reference/REFERENCES.md` and **view every image** in `assets/reference/` (subfolders: smash-characters, smash-stages, smash-ui, smash-vfx, animation-2d, mascots). Those files are internal reference only — never import them into scenes, never ship them (the folder is `.gdignore` + export-excluded).
2. Study official Godot 4 docs (this project is 4.7, GDScript only, Compatibility renderer, single-threaded web export):
   - Cutout animation: https://docs.godotengine.org/en/stable/tutorials/animation/cutout_animation.html
   - 2D skeletons: https://docs.godotengine.org/en/stable/tutorials/animation/2d_skeletons.html
   - AnimationPlayer: https://docs.godotengine.org/en/stable/classes/class_animationplayer.html
   - AnimationTree: https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html
   - 2D parallax (`Parallax2D`, not deprecated ParallaxBackground): https://docs.godotengine.org/en/stable/tutorials/2d/2d_parallax.html
   - CanvasItem shaders (a fragment shader cannot draw outside the sprite’s pixels — pad textures or use a back-sprite for outlines): https://docs.godotengine.org/en/stable/tutorials/shaders/your_first_shader/your_first_2d_shader.html
   - CPUParticles2D (prefer for web): https://docs.godotengine.org/en/stable/classes/class_cpuparticles2d.html
   - Camera2D: https://docs.godotengine.org/en/stable/classes/class_camera2d.html
   - 2D lights: https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html
   - Renderers (Compatibility is required for web): https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
   - Exporting for the Web: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html
3. Write `ART_DIRECTION.md` (style bible) **before any gameplay/art code changes**. It must include:
   - Palette, line weight, lighting rules (2–3 cel bands + rim).
   - A design sheet per mascot (parts breakdown, proportions, expressions).
   - Animation list per fighter: idle, run, jump, land, attack (neutral/side/up/down, air), specials, hurt, shield, dodge, KO — with frame counts and timings (anticipation, contact, follow-through).
   - VFX list: hit spark, impact flash, launch smoke trail, smear overlay, KO blast / screen-KO sting, dust, shield break.
   - Stage plans for **Rack 42**, **Latent Space**, and **Context Window**: Parallax2D layers, animated props (fans, LEDs, binary rain, caret blink, drifting clusters), lighting, ambient particles.
   - UI motion: title, animated character select, VS splash, in-match percents, GAME! sting, results with a winner pose.

## Chosen art direction: Bold outlined cel-2D (cutout puppets)

Saturated, ink-outlined, cel-shaded 2D. Clean silhouettes, 2–3-band shading, shader rim light. Fighters are multi-part mascot *puppets*, not logos and not Ultimate-style 3D models.

**Why this, not the alternatives:** Ultimate’s 3D cel look and Guilty Gear Strive’s 3D-anime renderer are not realistic on Godot 4 Compatibility + WebGL 2. Full Skullgirls frame-by-frame is too expensive for five movesets. Pure Rivals pixel art fights Dot, Hermes, and Jollybot. This is the Brawlhalla / All-Star Brawl path: Skeleton2D + Bone2D (or Node2D cutout chains) with Sprite2D / Polygon2D parts, AnimationPlayer + AnimationTree state machine, procedural squash-and-stretch on the root, and AnimatedSprite2D smear / impact / expression overlays (the official cutout doc explicitly supports mixing these). CPUParticles2D for hits, trails, dust, ambient. Camera2D with trauma shake and a KO zoom. Light2D for stage mood. Budget for 60 fps on the web export.

**Fighters (from `assets/reference/mascots/` and `assets/logos/`, never flat marks):**
- **Claw’d** — Claude’s pixel crab (clay `#D97757`, square eyes). Keep the 12×8 grid; animate it like a premium pixel fighter.
- **OpenAI Dot** — yellow plush with glasses and bow tie, not the Blossom logo.
- **Grok Bot** — round ball, slanted pill eyes, not the Grok chat logomark.
- **Hermes** — Nous Girl mascot, hair/cloth overlap, manga marks.
- **Muse** — Meta Jollybot mascot, not the three-line M.

## Then rebuild

- Replace still / weakly tweened fighter draws with the puppets and the animation list above. Squash and stretch, anticipation, follow-through, smears, hit-stop (hitlag already exists — make it *visible* with an impact frame), launch trails.
- Animate the whole setting: parallax, props, lights, ambient particles, slight crowd/atmosphere motion, screen shake, camera settle.
- Animate menus: character select that feels alive, VS splash, GAME!, results with the winner held in a pose.
- Game-feel: hit-stop, screen shake, KO zoom / blast line in the victim’s port color, particles on every meaningful hit.
- Keep Compatibility, GDScript only, single-threaded web export. No Forward+-only features. Do not load anything from `assets/reference/`.
- Run existing headless tests and add coverage if animation hooks can break combat. Check the result in **Play**.
- Commit progress as you go with clear messages. Log what you changed (and any leftover risk) in whatever log you already use for this project.

Make it look like an amazing, clean game. LOCK IN.

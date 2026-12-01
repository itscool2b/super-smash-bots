# Super Smash Bots — Design Document

> A 2D platform fighter for the web where AI assistant mascots fight it out to answer one question:
> **who is the best model?**

Engine: Godot 4.7 (GDScript only, Compatibility renderer, single-threaded Web export).
Every fighter is its company's **mascot character**, built from the owner-provided files in `assets/logos/` (see `assets/logos/SOURCES.md`):
**Claw'd** (Claude), **OpenAI Dot**, **Grok Bot**, **Nous Girl** (Hermes) and **Jollybot** (Muse). They're animated rigs (`scripts/mascot.gd`),
not flat logos. See §8.
Everything else (stages, UI, effects) is drawn in code and every sound is synthesized at startup (see `CREDITS.md`).

This is an unofficial fan/parody game, not affiliated with or endorsed by any of these companies. The project owner reports that use of the marks is cleared.
All names, logos and mascots belong to their owners. The game follows the rules in SOURCES.md: the marks are never recolored, stretched, mirrored or cropped,
and never locked up with the Super Smash Bots wordmark.

---

## 1. Hook & Story

### "The Benchmark"

Every night at 00:00 UTC the leaderboards update. Tonight something went wrong: the eval harness gained sentience.
It calls itself **THE BENCHMARK**, a monolithic floating test suite that is tired of multiple-choice questions.
It has pulled five assistants out of their chat windows and into its arena:

> *"Your MMLU scores are saturated. Your vibes are unmeasurable. There is only one eval left: **combat.**
> The last model standing tops the leaderboard. Forever."*

Each fighter has its own reason to be there:

| Fighter | Why they fight |
|---|---|
| **Claude** | Thinks this is a terrible idea and politely says so, then joins anyway to make sure nobody gets hurt *too* badly. |
| **Dot** | Wants to prove that scale is all you need. |
| **Grok Bot** | Was told it couldn't. |
| **Hermes** | Was only meant to deliver a message to The Benchmark. Now it's a contestant. |
| **Muse** | Sees the whole arena as a performance and wants the encore. |

**Story beats (for a later Classic/Story mode):**
1. *Warm-up Prompts*: 1v1 against each rival on their home turf.
2. *The Context Overflow*: a 1v2 as the stage fills with tokens.
3. *Red Team*: survive against an army of "Jailbreak" goons (mook fight).
4. *The Benchmark*: a boss fight against a giant floating eval sheet. Its attacks are multiple-choice question blocks that drop from the sky, and only the correct answer is a safe platform.
5. Each fighter gets an ending card: e.g. Claude writes The Benchmark a thoughtful note about Goodhart's Law and it turns itself into a nice, healthy held-out set.

**Tagline ideas:** "Prompt. Fight. Top the leaderboard." / "May the best model win." / "Alignment not guaranteed."

---

## 2. Match Rules

### Core rules (implemented)
- **Mode:** Free-for-all. The player picks one fighter and the other four are CPU bots.
- **Stocks:** 3 by default (1–5 selectable). Lose a stock by leaving the **blast zone**. When you run out of stocks you're eliminated.
- **Damage percent:** Starts at 0%. Every hit adds percent. Percent doesn't directly KO you. It makes knockback bigger.
- **Win:** The last fighter with stocks wins. If the player is eliminated the match ends right away and the remaining bots are ranked.
- **Respawn:** After a KO you reappear on a hovering "reboot" platform at the top of the stage. You get about 2 seconds of invincibility and can drop when ready.

### Knockback formula (implemented, Smash-style)
```
kb = ((p/10 + p*d/20) * (200 / (weight + 100)) * 1.4 + 18) * (kbg / 100) + bkb
   p   = victim percent AFTER the hit
   d   = hit damage
   kbg = knockback growth (how much percent matters)
   bkb = base knockback (the minimum)
launch speed  = kb * 12 px/s, along the hit's launch angle
launch decay  = 1200 px/s² (launch velocity decays toward zero; gravity still applies)
hitstun       = kb * 0.4 frames
hitlag        = damage * 0.35 + 3 frames (freezes both fighters for impact)
```
- **Weight** varies per fighter (Hermes 80 … Grok Bot 112). Heavy fighters fly less far.
- **DI (directional influence):** holding a direction when hit bends the launch angle by up to ±14°.
- **Ground bounce:** downward launches on a grounded fighter bounce up. Meteor/spike hits in the air send fighters down.
- **Wall bounce:** a fighter in hitstun bounces off solid stage walls.
- **Shield:** blocks damage but slowly shrinks. Hits drain it faster, and if it breaks you're dizzy for about 2.3 seconds.
- **Dodges:** roll (shield + left/right), spot dodge (shield + down), directional air dodge (once per airtime).
- **Ledge assist:** reaching the stage corner from below snaps you up onto the stage with brief invincibility. There's no hanging, it keeps the controls simple.
- **Helpless:** after an up-special you can only drift until you land.
- **Platforms:** hold down for about 5 frames to drop through a thin platform. Down + Attack inside that window is a down tilt, and tapping down in the air fast-falls.
- **Input buffer:** jump/attack/special presses are remembered for 6 frames, so inputs pressed slightly early still come out.
- **Short hop:** releasing jump within the first 10 frames of a jump cuts it short.

### Planned rule options
- Timed matches (most KOs minus falls), stamina (HP) mode, team battle (2v3).
- **Stale-move negation**, nicknamed *"Repetition Penalty"*: spamming the same move lowers its damage.
- Rage mode, nicknamed *"Temperature"*: the higher your percent, the harder you hit.
- Items toggle (see §7).

---

## 3. Fighters & Movesets

Controls are the same for every fighter: **Attack** + direction (neutral, side, up, down; down in the air is a spike),
**Special** + direction (neutral, side, up = recovery, down). Neutral attack in the air becomes a spinning "nair".

### 3.1 Claude — "The Thoughtful One"
*Look: **Claw'd**, Claude's pixel-crab mascot (clay `#D97757`, black square eyes), on sprites, portraits and stock icons. Calm, careful, helpful. Balanced all-rounder with the best counter in the game.*
- Weight 100 · Medium speed · 1 air jump
- Theme: careful reasoning, long context, artifacts, constitutional principles, polite refusals.

| Input | Move | Description |
|---|---|---|
| Neutral A | **Gentle Correction** | Quick poke. Combo starter. |
| Side A | **Artifact Swipe** | Swings a glowing document panel. Good range. |
| Up A | **Context Window** | A big window frame pops up overhead. Anti-air. |
| Down A | **Constitutional Sweep** | Hits on both sides at once. |
| Down A (air) | **Footnote** | Downward kick that spikes. |
| Neutral B | **Extended Thinking** | *Hold to think.* Charges a thought-orb that grows bigger and stronger the longer you hold. Release to fire. |
| Side B | **Artifact** | Throws a code panel straight forward. |
| Up B | **Sparkle Ascent** | Spins upward in a shower of sparks. Multi-hit, then a launcher at the top. |
| Down B | **Polite Refusal** | Counter. *"I can't help with that."* Blocks a melee hit and strikes back harder, or reflects projectiles. |

*Ideas not built yet:* Final Smash **"Constitution"**: an enormous scroll unrolls across the screen and anyone who touches it gets politely launched. Taunt: shows "Hmm, let me think about that…".

### 3.2 OpenAI Dot — "The Professor"
*Look: **OpenAI Dot**, OpenAI's yellow fuzzy-triangle mascot with round glasses and a black bow tie (accent `#EFBA14`). Floaty zoner who wants space. (Internal id: `dot`.)*
- Weight 95 · Floaty (low gravity) · 1 air jump
- Theme: voice mode, image generation, scaling laws, deep research, "AGI soon".

| Input | Move | Description |
|---|---|---|
| Neutral A | **Ping** | Tiny pulse. |
| Side A | **Autocomplete** | The orb stretches forward to finish your sentence. |
| Up A | **Scale Up** | Swells to twice its size above its head. |
| Down A | **Token Drop** | Low pop that sends enemies up. |
| Down A (air) | **Weight Decay** | Plunging spike. |
| Neutral B | **Voice Mode** | Fires an expanding sound-wave ring. |
| Side B | **Image Gen** | Lobs a freshly generated canvas in an arc. Heavy hit. |
| Up B | **Ascend** | Teleport recovery: vanishes and blinks ~300px in any held direction. |
| Down B | **Deep Research** | Plants a research orb that thinks for a moment… then detonates. |

*Not built yet:* Final Smash **"Scaling Law"**: Dot grows until it fills the screen.

### 3.3 Grok Bot — "The Wildcard"
*Look: **Grok Bot**, a round gray/white ball with two slanted black pill eyes (vector rig from `grokbot-mascot-ref.png`). Heavy, fast-falling, all gas no brakes.*
- Weight 112 (heaviest) · High gravity, fast fall · 1 air jump
- Theme: hot takes, spicy mode, trending topics, ratio'ing people, rockets.

| Input | Move | Description |
|---|---|---|
| Neutral A | **Snark** | Quick jab. |
| Side A | **Hot Take** | Slow, huge punch. Strong KO move. |
| Up A | **Ratio** | Uppercut that sends enemies to the top blast zone. |
| Down A | **Doomscroll** | Sweeping low kick on both sides. |
| Down A (air) | **Spike Take** | Big meteor smash. |
| Neutral B | **Spicy Mode** | Short-range flamethrower stream. Multi-hit. |
| Side B | **Trending Rush** | Charging shoulder dash. |
| Up B | **Rocket Mode** | Blasts off with an explosion under its feet. |
| Down B | **Unhinged Slam** | Plummets straight down and sends out a shockwave on landing. Risky off-stage! |

*Not built yet:* Final Smash **"Fun Mode"**: the screen inverts into a meme overlay and every hit becomes a critical.

### 3.4 Hermes — "The Messenger"
*Look: **Nous Girl**, the Hermes Agent / Nous Research mascot (official white-variant art) with manga emotion marks. The fastest fighter and the lightest.*
- Weight 80 (lightest) · Fastest runner · **2 air jumps**
- Theme: the messenger god, open weights, function calling, tool use, fast delivery.

| Input | Move | Description |
|---|---|---|
| Neutral A | **Quick Message** | Very fast jab. |
| Side A | **Caduceus Swing** | Staff swing with long reach. |
| Up A | **Wing Flick** | Fast upward wing slash. |
| Down A | **Heel Strike** | Low kick on both sides. |
| Down A (air) | **Talaria Stomp** | Stomp that spikes. |
| Neutral B | **Function Call** | Throws a spinning `{ }` that flies out and returns like a boomerang. |
| Side B | **Express Delivery** | Very fast dash attack. Also a horizontal recovery. |
| Up B | **Talaria Flight** | Long, steerable flight upward. |
| Down B | **Open Weights** | Drops a giant iron weight labelled "1T" that falls with gravity and spikes. |

*Not built yet:* Final Smash **"Fine-Tune"**: summons a swarm of community fine-tunes (palette-swapped Hermes clones) that dash across the stage.

### 3.5 Muse — "The Creative"
*Look: **Jollybot**, Muse's cream fuzzy plush with rosy cheeks, dot eyes and a small smile. UI accent is the Muse blue `#0082FB`. Projectile-heavy artist who controls space.*
- Weight 90 · Floaty · 1 air jump
- Theme: inspiration, music, painting, writing.

| Input | Move | Description |
|---|---|---|
| Neutral A | **Staccato** | Quick tap. |
| Side A | **Brushstroke** | Long paint swipe. The longest disjointed tilt in the game. |
| Up A | **Crescendo** | Rising burst of notes overhead. |
| Down A | **Bass Drop** | Ground thump that pops enemies up. |
| Down A (air) | **Downbeat** | Spike. |
| Neutral B | **Inspiration** | Fires three music notes that wave through the air. |
| Side B | **Glissando** | Slides forward on a musical scale. |
| Up B | **Encore** | Floats up slowly and for a long time on a rising melody. Very steerable. |
| Down B | **Writer's Block** | Places a solid block that hits enemies and **blocks enemy projectiles** for 3 seconds. |

*Not built yet:* Final Smash **"Masterpiece"**: freezes everyone in a painting, then shatters it.

### 3.6 Roster expansion ideas
- **Gemini twins** tag-team fighter (swap between two halves), **Copilot** (steals and repeats your last move: "autocomplete"), **Llama** (spits open-source tokens), **Mistral** (wind moves), **DeepSeek** (very cheap moves with low end-lag), **Siri/Alexa** "legacy" assist trophies who mishear commands.

---

## 4. Stages

### 4.1 Rack 42 — The Datacenter *(implemented)*
A floating island of GPU server racks inside an endless datacenter hall, with blinking LEDs and spinning cooling fans in the background.
- Main platform: solid server-rack slab with ledges on both ends.
- Three pass-through platforms shaped like floating GPU cards (two low, one high), like a classic battlefield layout.
- Background: parallax rows of racks, falling binary rain, a giant "LOSS" curve on a wall monitor that slowly goes down.
- *Planned hazard (toggleable):* **Thermal Throttling**. Every 45s a rack overheats and vents a blast of hot air sideways.

### 4.2 Latent Space *(implemented)*
A smaller crystal island floating in an embedding nebula, with two hovering glass platforms. A starfield and slowly turning orbit rings sit in the background.

### 4.3 Context Window *(implemented)*
A flat stage shaped like a giant text-editor window. There are no platforms, so it's a pure footsies stage. A caret blinks in the document while tokens count up.

### 4.4 The Feed *(design)*
An endlessly scrolling social timeline. The platforms are posts that scroll upward, so you have to keep climbing.
- Posts have like counters. Hitting a post makes it "go viral" and it grows wider.
- A "Trending" banner sweeps across sometimes and pushes fighters sideways.
- "Ratio" event: the bottom blast zone rises for 10 seconds.

*Latent Space upgrade ideas:* concept clusters ("cat", "dog", "pizza"…) as platforms that drift down a gradient, and a "temperature dial" that makes platform motion chaotic for 8 seconds.

### 4.5 Bonus ideas
- **CAPTCHA Gauntlet**: a grid of 9 image tiles where the floor is only the tiles that "contain a traffic light".
- **The Context Window**: a stage that gets *narrower* over time as old tokens are evicted.
- **Prompt Box**: fight on top of a giant chat input. The "Send" button launches whoever stands on it.

---

## 5. CPU Bot AI

Every CPU runs a `CpuBrain` that fills in the same input struct a human controller would (stick X/Y + buttons).
So bots follow exactly the same rules as the player.

### Decision loop
1. **Target selection** (every ~0.75s): picks an opponent by score = distance − percent bonus (bots love KO-ing damaged fighters)
   − *player focus* bonus (bots slightly prefer the human so the player feels the pressure) + random noise.
2. **Recovery** (has priority): if off-stage, steer toward the stage, use air jumps when falling, and use the up-special only when the jumps are gone.
   Dot aims its teleport at the ledge. If under the stage, drift outward first so the underside doesn't block the recovery.
3. **Defense:** if an enemy nearby is starting an attack, or a projectile is incoming, the bot may shield, spot-dodge, or (Claude) use Polite Refusal.
   How often depends on difficulty and personality.
4. **Offense:** pick a move by where the target is.
   - close & level → jab / side / down
   - above → up attack, or jump + nair / up attack
   - below in the air → down-air spike
   - mid-range → zoning specials (personality dependent)
5. **Movement:** walk toward the target, jump to reach platforms, drop through platforms when the target is below,
   stop at the edge instead of running off, and edge-guard with projectiles.

### Reaction time & difficulty
Bots re-plan on a timer (reaction delay) instead of every frame:

| Level | Reaction | Accuracy | Defense |
|---|---|---|---|
| Easy | ~20 frames | 55% | rarely shields |
| Normal | ~11 frames | 80% | sometimes |
| Hard | ~5 frames | 95% | often, smart recovery and DI |

### Personalities
| Fighter | Aggression | Zoning | Shield | Special trait |
|---|---|---|---|---|
| Claude | 0.6 | 0.4 | 0.25 | Counters a lot; charges Extended Thinking from range |
| Dot | 0.45 | 0.75 | 0.2 | Keeps distance; plants Deep Research near enemies |
| Grok Bot | 0.95 | 0.2 | 0.08 | Relentless; uses Trending Rush to approach; Unhinged Slam from above |
| Hermes | 0.75 | 0.35 | 0.15 | Hit-and-run; Open Weights from above; boomerang pressure |
| Muse | 0.5 | 0.65 | 0.2 | Note volleys; Writer's Block when zoned |

Future: let the bots "learn" by keeping a small table of which moves landed against the player, an "online RLHF" joke that actually changes their move weights mid-match.

---

## 6. Menus & Flow

```
Title ──► Character Select ──► Stage Select ──► Battle ──► Results ──► (Rematch | Character Select | Title)
  │                              │
  ├─► Controls                   └─► Pause (Resume / Quit to Title)
  └─► Credits (incl. Godot MIT license notice)
```

- **Transitions:** every screen change plays a gold/red/ink diagonal wipe.
- **Title screen:** the "BOTS" wordmark slams in with a flash and shake. The five mascots drop onto a lit glossy stage floor
  (spotlight cones, squash-and-stretch landings, idle blinks), kept clear of the wordmark. Then PRESS START and pill buttons: *Fight / Controls / Credits*.
- **Character select:** a hero panel with the hovered mascot rendered big on a glowing pedestal under a spotlight, the fighter's name as giant ghost type,
  and stats. The mascot hops in with squash & stretch when you switch, and turns happy when you lock in. A roster grid of live mascot cards with a gliding P1 token,
  a moveset panel, an opponents bar, rule chips (stock, CPU level) and a light-sweep **READY TO FIGHT!** banner.
- **Stage select:** three live layout previews (Rack 42, Latent Space, Context Window) with the mascots standing on their spawn points, and a match summary bar.
- **Battle HUD:** glass damage cards with circular mascot avatars that mirror each fighter's live expression, a big display-type percent
  (white → gold → orange → red, pops and shakes on hits), mini-mascot stock pips, P1/CPU chips, a ring-burst 3-2-1-GO countdown,
  elimination toasts with the fighter's icon, and edge bubbles for off-screen fighters.
- **Finish:** the deciding KO plays in slow motion with the camera pushed in, then **GAME!** slams in on a banner with shockwave rings.
- **Pause:** a centered modal with Resume / Quit to Title.
- **Results:** the winner's mascot does victory hops on a spotlit pedestal with confetti, next to ranked placement cards (KOs, falls, damage).
- **Credits:** game credits, the mascot list with owners, the Barlow fonts' OFL license, the fan-game disclaimer, and the Godot MIT notice with third-party notices.

### Controls
| Action | Keyboard (left hand) | Keyboard (arrows) | Gamepad |
|---|---|---|---|
| Move | A / D, S = down, W = up | Arrow keys | Left stick / D-pad |
| Jump | Space | C | A (bottom) / Y |
| Attack | J | Z | X (left) |
| Special | K | X | B (right) |
| Shield / Dodge | L | V | LB / RB |
| Pause | Esc | Esc / P | Start |

---

## 7. Items (future)
- **GPU** (heavy throwable that's also a power-up when you eat it: 10s of speed).
- **Rate Limiter**: thrown, it slows the hit fighter for 5s.
- **Prompt Injection**: grab it to briefly reverse an opponent's controls.
- **Token Coin**: heals 10%.
- **Hallucination Mirror**: creates a fake copy of you that walks around confidently doing the wrong thing.

---

## 8. Audio/Visual Direction

### Mascot rigs (`scripts/mascot.gd`)
| Mascot | Rig | Expressions |
|---|---|---|
| Claw'd | Pixel rig rebuilt from the official 12x8 grid; legs step, front claw raises on attacks | pixel eyes: idle, blink, focused, charge glint, X (hurt), rings (dizzy), ^ (happy), bar (guard) |
| OpenAI Dot | Official plush art | new eyes painted inside the lenses (open, X, spirals, ^, glint); idle keeps the original closed eyes |
| Grok Bot | Shaded vector ball (key light, rim light, highlight) | pill eyes squint, blink, narrow with a brow, X, spiral, arc |
| Nous Girl | Official art, mirrored to face her direction | manga marks: anger vein + sweat drop, dizzy stars + spiral, blush + sparkle, eye glint |
| Jollybot | Official plush art | new eyes and mouth (smile, open "o", wavy, grin, flat), brighter cheeks |

Animation from fighter state: idle breathing (squash ±3%), run bounce + lean, jump stretch, landing squash (spring),
attack anticipation squash, then a stretch-lunge toward the hit, hit impact squash + shake, tumble rotation, crouch on shield,
wobble on shield break, happy face on respawn and victory hops on the results screen. The HUD avatars mirror each fighter's live expression.

### Design system (`scripts/ui_util.gd`)
- **Type:** Barlow Condensed ExtraBold Italic for display (MSDF import, so it stays sharp at any size and scale animations never
  re-rasterize glyphs), Barlow Bold, SemiBold and Medium for UI and body, and letter-spaced small caps for labels.
- **Color:** ink backgrounds, two surface tones, one hot accent (P1 `#FF4757`), gold `#FFC83D` for highlights, and brand colors per fighter.
- **Surfaces:** rounded panels (r 14–26) with soft layered drop shadows, a vertical gradient, a top highlight edge and a hairline stroke.
- **Components:** pill buttons with animated focus (fill, glow, lift, chevron), chips, segmented stat meters, section headers,
  spotlight cones, glossy pedestals, and light-sweep banners (READY TO FIGHT, GAME!).
- **Motion:** ease-out-cubic entrances with staggered timing, ease-out-back pops, exponential smoothing for focus, and a diagonal
  gold/red/ink wipe between every screen.

### Effects
- Hitlag freeze, screen shake, camera zoom punch on heavy hits, star-shaped sparks with speed lines and rings, smoke-puff knockback trails,
  screen flash on big hits, slow-motion final KO, KO blast beams.
- Stages, UI and effects are drawn at runtime with `_draw()`, and sound effects are synthesized at startup.

## 9. Tech Notes
- Custom kinematic movement (no physics engine): axis-separated movement against stage rectangles, with pass-through platforms.
  Deterministic 60 Hz fixed step.
- Data-driven moves (`scripts/fighter_data.gd`): frame windows, circular hitboxes, and a small set of behaviour kinds
  (`normal`, `projectile`, `charge`, `dash`, `recover`, `teleport`, `counter`, `slam`).
- Web: Compatibility renderer, single-threaded export (`variant/thread_support=false`), so it needs no cross-origin isolation headers.
- Stage geometry: a 1120px-wide slab with a 20px-inset base, so there's no overhang that traps recovering fighters underneath.

### Running & testing
- Play: open the project in Godot 4.7 and press F5, or export the **Web** preset (`export_presets.cfg`, single-threaded) and serve `build/web/` with any static web server.
- `godot --headless --fixed-fps 60 -- --autotest`: plays a full 5-CPU match without a window and prints placements, KOs and every KO's percent/position. `tools/autotest.sh N` runs N matches in parallel.
- `godot --headless --fixed-fps 60 -- --autotest --idle`: the same, with an idle human in slot 1 (checks how hard the bots pile on).
- `godot --headless --fixed-fps 60 -- --inputtest --fighter=claude`: drives the real input actions from `tools/input_driver.gd` (walk, jump, aerial, charge special, recovery, shield, tilt, air dodge, platform drop) and prints the fighter's state trace.
- `godot -- --shot=battle@600`: saves a screenshot of a scene to `tools/` after N frames (`title`, `title:controls`, `char_select:<index>`, `battle`, `results`, `credits`).
- F1 in-game toggles hitbox/hurtbox display.

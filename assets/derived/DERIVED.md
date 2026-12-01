# Derived game sprites

Transparent PNGs made from the owner-provided mascot images by `tools/make_cutouts.py`
(run it with `python3 -I tools/make_cutouts.py`). The originals in `assets/logos/` are not modified.

| File | Made from | Used in game |
|---|---|---|
| `openai-dot-cutout.png` | `assets/logos/openai-dot.png` (OpenAI Dot) | yes: OpenAI's fighter body |
| `muse-jollybot-cutout.png` | `assets/logos/muse-jollybot-avatar.png` (Jollybot) | yes: Muse's fighter body |
| `claude-clawd-cutout.png` | `assets/logos/claude-clawd.png` (Claw'd), cropped above the caption | no: Claw'd is drawn by a pixel rig rebuilt from the same grid |
| `grokbot-mascot-cutout.png` | `assets/logos/grokbot-mascot-ref.png` (Grok Bot) | no: Grok Bot is drawn by a vector rig |

What the script does: only background pixels connected to the image border become transparent, and anti-aliased
edge pixels are un-mixed from the background color so there's no light halo. No pixel of a mascot is redrawn, moved or resampled.
In the game, expression overlays (eyes, mouths) are drawn on top at runtime by `scripts/mascot.gd`.

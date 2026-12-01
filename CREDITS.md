# Credits & Licenses

## Super Smash Bots
An unofficial fan/parody platform fighter. The game's code, stages, UI and effects (drawn at runtime with `_draw()`) and
sound effects (synthesized at startup in `scripts/game.gd`) were all made for this project. The fighters use the owners' marks and mascots listed below.

**Disclaimer:** Claude, OpenAI, Grok, Grok Bot, Hermes, Muse and related names, logos and mascots
are trademarks of their respective owners. This project is not affiliated with or endorsed by any of them.
Official brand files now live in `assets/logos/`; see `assets/logos/SOURCES.md` for exact source URLs and
each company's usage guidelines. They remain the owners' trademarks and copyrights.

## Outside assets

| Asset | Used for | Source | License |
|---|---|---|---|
| Godot Engine 4.7.2 | Game engine and runtime (including the web export) | https://godotengine.org | MIT (see below) |
| Barlow / Barlow Condensed fonts | All UI text | Google Fonts (`ofl/barlow`, `ofl/barlowcondensed`) | SIL OFL 1.1 (see Fonts below) |

Official brand logos and mascot stills were added under `assets/logos/`. They are listed below and documented in `assets/logos/SOURCES.md`.
If you add any further outside assets, list them here with source and license, and add them to the in-game credits (`scripts/credits.gd`).

## Official brand assets

These files were downloaded from official company press kits, brand pages, official websites, official GitHub orgs, or official app icons. They are not open-licensed artwork (except where a source repo is MIT, which does not grant trademark rights). Use them according to each owner's guidelines in `SOURCES.md`.

| Asset | Used for | Source | License |
|---|---|---|---|
| `assets/logos/claude.svg`, `claude.png`, `claude-icon-rounded.svg`, `claude-icon-rounded.png` | Claude spark symbol and official app icon | Anthropic press kit: https://www.anthropic.com/press-kit (CDN zip https://assets.claude.com/ae59ca4ca194dac9c9dc3bc78c5829468cb0e8af.zip) | Official Anthropic / Claude brand assets; all rights reserved by Anthropic. Newsroom: https://www.anthropic.com/news |
| `assets/logos/openai.svg`, `openai.png`, `openai-white.svg`, `openai-white.png` | OpenAI Blossom (the official compact mark) | Official pack linked from https://openai.com/brand/ : https://cdn.openai.com/brand/openai-logos.zip | Official OpenAI brand assets; all rights reserved by OpenAI. Guidelines: https://openai.com/brand/ |
| `assets/logos/grokbot.png`, `grokbot-characters.png` | Official Grok Bot iOS app icon and official product character art | App icon from the official "Grok Bot" iOS listing (Apple ID 6794501026), linked at https://grok.com/bot/download ; character art from https://grok.com/product/bot/opengraph-image.png | Official SpaceXSI / Grok Bot brand assets; all rights reserved. Guidelines: https://x.ai/legal/brand-guidelines |
| `assets/logos/grok-logomark.svg`, `grok-logomark.png`, `grok-logomark-white.svg`, `grok-logomark-white.png` | Official Grok chat logomark (distinct from the Grok Bot character) | https://data.x.ai/logos/xAI_Grok_Assets.zip | Official Grok brand assets; all rights reserved. Use exactly as provided, no alteration (https://x.ai/legal/brand-guidelines) |
| `assets/logos/hermes.svg`, `hermes.png`, `hermes-white.svg` | Official Nous Girl mascot (Hermes Agent / Nous Research) | https://raw.githubusercontent.com/NousResearch/hermes-agent/main/assets/nous-girl-black.svg and `nous-girl-white.svg` (`hermes.png` is a local 2048px raster of the official black SVG) | Source files are in the MIT-licensed hermes-agent repo (Copyright 2025 Nous Research). The Nous Girl mark remains a Nous Research trademark. |
| `assets/logos/muse.svg`, `muse.png`, `muse-app-icon.svg`, `muse-app-icon.png`, `muse-jollybot.jpg`, `muse-jollybot-avatar.png` | Official Muse "M" logo, app icon, and Jollybot mascot stills | https://muse.ai/images/hatch/muse-logo.svg , https://muse.ai/images/landing/brand/muse-app-icon.svg , official iOS app "Muse from Meta" (Apple ID 6760173601), https://muse.ai/images/landing/brand/og-image.jpg , https://muse.ai/images/landing/brand/hatch-avatar-134.webp | Official Meta / Muse brand assets; all rights reserved by Meta Platforms, Inc. Product: https://muse.ai/ |

## Which files the game actually uses

Every fighter is its company's mascot (direction from the project owner; see the bottom of `assets/logos/SOURCES.md`).

| Fighter | Mascot | Built from | How it's drawn |
|---|---|---|---|
| Claude | Claw'd | `assets/logos/claude-clawd.png` | Cutout puppet on the official 12x8 grid: pixel blocks, pinching claws, scuttling legs |
| OpenAI | OpenAI Dot | `assets/logos/openai-dot.png` | Plush puppet: fuzzy rounded triangle, round glasses, bow tie, floating mitts |
| Grok Bot | Grok Bot | `assets/logos/grokbot-mascot-ref.png` | Puppet: glossy gray ball, slanted pill eyes, floating mitts |
| Hermes | Nous Girl | `assets/logos/hermes.png` / `hermes.svg` | Chibi manga puppet: blunt bob with the jagged shine, headband, sailor top, winged sandals, caduceus |
| Muse | Jollybot | `assets/logos/muse-jollybot.jpg`, `muse-jollybot-avatar.png` | Plush puppet: cream bean body, peach face panel, rosy cheeks, headphones |

Since the art overhaul (see `ART_DIRECTION.md`), every fighter is an original cutout puppet drawn in code (`scripts/puppet/puppet_designs.gd`, animated by `scripts/puppet/puppet_anims.gd`). The puppets are built from the official mascot designs above as vector shapes, so no mascot image file is drawn in game.
The earlier image-based rigs (`scripts/mascot.gd`, `assets/derived/` cutouts made by `tools/make_cutouts.py`, see `assets/derived/DERIVED.md`) are no longer drawn and remain only as legacy code.
All visual effects frames in `assets/fx/` (smears, hit spark, particles, manga marks) are original, generated by `tools/bake_fx.gd`.
All other files in `assets/logos/` (Claude Spark, OpenAI Blossom, Grok app icon and logomarks, Muse M, app icons, SVG duplicates)
are kept for reference but set to skip import, so they are not in the exported game.

## Internal art reference (not shipped)

`assets/reference/` holds screenshots and key art used only as an internal style and animation reference for the art overhaul. It includes official Super Smash Bros. Ultimate images from nintendo.com and smashbros.com, SmashWiki copies of official materials, and official Steam store screenshots from Brawlhalla, Rivals of Aether / Rivals of Aether II, Skullgirls 2nd Encore, Nickelodeon All-Star Brawl, and GUILTY GEAR -STRIVE-, plus copies of our existing mascot stills. Those third-party images remain copyright of Nintendo, Sora Ltd., and the respective game publishers. They must not be redistributed, bundled in a build, or used as in-game textures.

The folder has a `.gdignore` (Godot will not import it) and is listed in the Web export `exclude_filter`. See `assets/reference/REFERENCES.md` for each file, its source URL, and what to study in it. Mascot copies in `assets/reference/mascots/` are duplicates of files already documented above and in `assets/logos/SOURCES.md`.

## Fonts

| Font | Files | Source | License |
|---|---|---|---|
| Barlow Condensed (ExtraBold Italic, Bold Italic) | `assets/fonts/BarlowCondensed-*.ttf` | Google Fonts repo, `ofl/barlowcondensed` (github.com/google/fonts) | SIL Open Font License 1.1 (`assets/fonts/BarlowCondensed-OFL.txt`) |
| Barlow (Bold, SemiBold, Medium) | `assets/fonts/Barlow-*.ttf` | Google Fonts repo, `ofl/barlow` (github.com/google/fonts) | SIL Open Font License 1.1 (`assets/fonts/Barlow-OFL.txt`) |

Copyright 2017 The Barlow Project Authors (https://github.com/jpt/barlow). The license text ships with the game and is shown on the in-game Credits screen.

## Godot Engine license

The in-game **Credits** screen shows this notice, read at runtime with `Engine.get_license_text()`,
along with the engine's third-party component list (`Engine.get_copyright_info()`) and their license texts
(`Engine.get_license_info()`).

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

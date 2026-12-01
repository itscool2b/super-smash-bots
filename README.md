# Super Smash Bots

**Play it now: <https://supersmashbots.com>**

A Super Smash Bros-style 2D platform fighter where the roster is AI assistant mascots. Pick one and fight the other four as CPU bots. Rack up damage percent, then launch them off the stage.

It was built in [Ghost ADE](https://onghost.dev) with Claude Code (Opus 5.5) driving Godot 4, and ships as a single-threaded Godot web export.

![Match start on Rack 42](docs/match.png)

## The fighters

| Fighter | Mascot of |
|---|---|
| **Claw'd** | Claude (Anthropic) |
| **OpenAI Dot** | OpenAI |
| **Grok Bot** | Grok Bot |
| **Nous Girl** | Hermes (Nous Research) |
| **Jollybot** | Muse (Meta) |

Each fighter is a cutout puppet with its own animation set, specials and CPU personality. There are three stages: **Rack 42** (a datacenter), **Latent Space** and **Context Window**.

![Title screen](docs/title.png)
![Results screen](docs/results.png)

## Controls

| Action | Key |
|---|---|
| Move | `W` `A` `S` `D` |
| Jump | `Space` |
| Attack | `J` |
| Special | `K` |
| Shield | `L` |
| Pause | `Esc` |

The game runs in desktop browsers with WebGL 2 (Chrome, Edge or Firefox recommended; Safari's WebGL 2 support is less reliable).

## Building it yourself

1. Install **Godot 4.7** (standard build; the game is GDScript only, so no .NET) and the matching **web export templates**.
2. Open `project.godot`. It uses the **Compatibility** renderer (WebGL 2 on the web).
3. Run it from the editor, or export the **Web** preset from *Project → Export*, or from the command line:
   ```sh
   godot --headless --export-release "Web" build/web/index.html
   ```
   The export is single-threaded, so it does not need `SharedArrayBuffer` or cross-origin isolation headers and works on any static host.

Docs worth reading: [ART_DIRECTION.md](ART_DIRECTION.md) (style bible), [DESIGN.md](DESIGN.md) (rules, movesets, stages, CPU AI) and [DEVLOG.md](DEVLOG.md) (how it was built).

## Deploying (Cloudflare)

`deploy/` holds the Cloudflare Worker that serves supersmashbots.com:

- Everything in `build/web` except `index.wasm` is uploaded as [Workers Static Assets](https://developers.cloudflare.com/workers/static-assets/).
- `index.wasm` (~39.5 MB) is larger than the 25 MiB per-file Static Assets limit, so it's stored in the R2 bucket `super-smash-bots-wasm`. The Worker streams it through the `WASM_BUCKET` binding with `Content-Type: application/wasm`.
- `supersmashbots.com` and `www.supersmashbots.com` are attached as Worker custom domains.

### Analytics and admin panel

The Worker also runs first for the game page, `/api/*` and `/admin*` (`assets.run_worker_first`):

- Each load of the game page is counted in a [D1](https://developers.cloudflare.com/d1/) database (`ssb-analytics`, schema in `deploy/migrations/`) with the referring host, country (`request.cf`) and device type. No IPs are stored: a visitor is a hash of IP + User-Agent + a random salt that rotates daily and is then deleted.
- The Worker injects a small heartbeat script into `index.html` that pings `/api/t` every 30 s while the tab is visible, so "active now" (last 2 minutes) is real. It also reports when the engine finishes loading, and `battle.gd` reports match start/end through `JavaScriptBridge`.
- `/admin` is a password-protected dashboard (active now, today / 7 / 30-day visits and uniques, daily chart, referrers, countries, devices, recent sessions; auto-refreshes). Login sets an HTTP-only, signed session cookie. It is `noindex` and login attempts are rate limited.
- The password is stored as a PBKDF2 hash. Login uses a hash in D1 (`admin_config`) if one has been set, otherwise the `ADMIN_PASSWORD_HASH` Worker secret. Set the fallback hash with `wrangler secret put ADMIN_PASSWORD_HASH` (format `pbkdf2-sha256$100000$<salt b64>$<hash b64>`) and `wrangler secret put SESSION_SECRET` (any long random string). A one-time `/admin/setup?token=...` page (token = `ADMIN_SETUP_TOKEN` secret, single-use) can store a new hash in D1 so a password manager can generate and save the login.
- A daily cron keeps 90 days of rows and deletes old salts.

To deploy, export the web build, then run:

```sh
export CLOUDFLARE_API_TOKEN=...   # Workers Scripts, Workers R2 Storage, and Workers Routes / DNS edit on the zone
export CLOUDFLARE_ACCOUNT_ID=...
./deploy/deploy.sh
```

`deploy.sh` creates the D1 database if needed, writes `deploy/wrangler.deploy.toml` (gitignored) with its real id, applies migrations, uploads `index.wasm` to R2 and deploys.

## Credits and legal

See [CREDITS.md](CREDITS.md) for the engine, fonts and every brand asset with its source and license. Godot Engine is MIT-licensed, and its notice is also on the in-game credits screen.

All names, logos and mascots belong to their owners. Super Smash Bots is not affiliated with or endorsed by them. Super Smash Bros. is a trademark of Nintendo; this game is not affiliated with or endorsed by Nintendo.

Copyright © 2026 Arjun Bajpai. All rights reserved. The source is public to read, but no license is granted to reuse it.

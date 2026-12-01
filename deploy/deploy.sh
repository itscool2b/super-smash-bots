#!/usr/bin/env bash
# Deploy build/web to Cloudflare (Worker + Static Assets + R2 for index.wasm).
# Needs CLOUDFLARE_API_TOKEN (and CLOUDFLARE_ACCOUNT_ID) with Workers Scripts, R2 and
# Workers Custom Domains / DNS edit permissions for the supersmashbots.com zone.
set -euo pipefail
cd "$(dirname "$0")"
WEB=../build/web
[ -f "$WEB/index.wasm" ] || { echo "Export the Web preset to build/web first"; exit 1; }

rm -rf public && mkdir public
cp _headers public/
for f in "$WEB"/*; do
  case "$f" in *.import|*.wasm) continue;; esac
  cp "$f" public/
done

export WRANGLER_CACHE_DIR="${WRANGLER_CACHE_DIR:-/tmp/wrangler-cache}"
W="npx --yes wrangler@4"

# Analytics D1: create once, then render a deploy config with the real database_id
# (kept out of the public repo; wrangler.deploy.toml is gitignored).
$W d1 create ssb-analytics >/dev/null 2>&1 || true
DB_ID=$($W d1 list --json 2>/dev/null | python3 -c 'import sys,json; print(next(d["uuid"] for d in json.load(sys.stdin) if d["name"]=="ssb-analytics"))')
sed "s/FILLED_IN_BY_DEPLOY_SH/$DB_ID/" wrangler.toml > wrangler.deploy.toml
$W d1 migrations apply ssb-analytics --remote -c wrangler.deploy.toml

npx --yes wrangler@4 r2 bucket create super-smash-bots-wasm 2>/dev/null || true
npx --yes wrangler@4 r2 object put super-smash-bots-wasm/index.wasm \
  --file "$WEB/index.wasm" --content-type application/wasm --remote
$W deploy -c wrangler.deploy.toml

# First time only, set the admin secrets (see README):
#   $W secret put ADMIN_PASSWORD_HASH -c wrangler.deploy.toml
#   $W secret put SESSION_SECRET -c wrangler.deploy.toml
#   $W secret put ADMIN_SETUP_TOKEN -c wrangler.deploy.toml

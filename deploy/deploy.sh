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

npx --yes wrangler@4 r2 bucket create super-smash-bots-wasm 2>/dev/null || true
npx --yes wrangler@4 r2 object put super-smash-bots-wasm/index.wasm \
  --file "$WEB/index.wasm" --content-type application/wasm --remote
npx --yes wrangler@4 deploy

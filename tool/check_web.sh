#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp tool/web_smoke.mjs "$tmp/"
npm install --prefix "$tmp" --ignore-scripts --no-audit --no-fund playwright-core@1.66.1
mkdir "$tmp/site"
ln -s "$PWD/build/web" "$tmp/site/HealthCapital"
python3 -u -m http.server 0 --bind 127.0.0.1 --directory "$tmp/site" >"$tmp/server.log" 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true; rm -rf "$tmp"' EXIT
for i in {1..100}; do
  port=$(awk '/Serving HTTP/{print $6; exit}' "$tmp/server.log")
  if [[ -n "$port" ]]; then break; fi
  sleep .1
done
test -n "$port"
node "$tmp/web_smoke.mjs" "http://127.0.0.1:$port/HealthCapital/"

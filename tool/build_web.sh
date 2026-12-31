#!/usr/bin/env bash
set -euo pipefail
dart run llamadart:web_setup --no-index-html
dart run llamadart:web_setup --check
flutter build web --no-pub --release --no-web-resources-cdn --base-href /HealthCapital/
# Publish only the Flutter web output. Exclude source maps and local configuration.
if find build/web \( -type l -o -name '*.map' -o -name '*.dart' -o -name '*.gguf' -o -name '.env*' -o -name '*.key' -o -name '*.pem' \) | grep .; then
  echo 'Unexpected files in web artifact' >&2
  exit 1
fi

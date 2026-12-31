#!/usr/bin/env bash
set -euo pipefail
tests=(test/browser_fixtures.dart)
for f in test/*_test.dart; do
  case "$f" in
    test/api_test.dart|test/drawing_chat_test.dart|test/model_test.dart|test/vault_native_test.dart) continue ;;
  esac
  tests+=("$f")
done
flutter test --no-pub --platform chrome -r expanded "${tests[@]}"

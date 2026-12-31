#!/usr/bin/env bash
set -euo pipefail
fixture="test/browser_languages_$$.dart"
trap 'rm -f "$fixture"' EXIT
dart tool/browser_language_fixture.dart > "$fixture"
tests=(test/browser_fixtures.dart "$fixture")
for f in test/*_test.dart; do
  case "$f" in
    test/languages_test.dart|test/api_test.dart|test/drawing_chat_test.dart|test/model_test.dart|test/vault_native_test.dart) continue ;;
  esac
  tests+=("$f")
done
flutter test --no-pub --platform chrome -r expanded "${tests[@]}"

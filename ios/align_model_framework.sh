#!/bin/sh
# Flutter generates a wrapper with its own deployment target. Apple validates
# the framework's minimum against the actual Mach-O deployment target.
set -eu
[ "$PLATFORM_NAME" = iphoneos ] || exit 0
framework="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/llamadart.framework"
plist="$framework/Info.plist"
minimum=$(xcrun vtool -show-build "$framework/llamadart" | awk '$1=="minos"{print $2; exit}')
test -n "$minimum"
if [ "$(plutil -extract MinimumOSVersion raw "$plist")" != "$minimum" ]; then
  plutil -replace MinimumOSVersion -string "$minimum" "$plist"
  if [ "${CODE_SIGNING_ALLOWED:-YES}" != NO ] && [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$framework"
  fi
fi

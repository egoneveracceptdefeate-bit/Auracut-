#!/usr/bin/env bash
# Adds the Media3 dependencies to the Android app module that
# `flutter create` generated. Safe to run more than once.
set -euo pipefail

MEDIA3_VERSION="1.8.0"

if [ -f android/app/build.gradle.kts ]; then
  FILE=android/app/build.gradle.kts
  if ! grep -q "media3-transformer" "$FILE"; then
    cat >> "$FILE" <<EOF

dependencies {
    implementation("androidx.media3:media3-transformer:${MEDIA3_VERSION}")
    implementation("androidx.media3:media3-effect:${MEDIA3_VERSION}")
    implementation("androidx.media3:media3-common:${MEDIA3_VERSION}")
}
EOF
  fi
elif [ -f android/app/build.gradle ]; then
  FILE=android/app/build.gradle
  if ! grep -q "media3-transformer" "$FILE"; then
    cat >> "$FILE" <<EOF

dependencies {
    implementation 'androidx.media3:media3-transformer:${MEDIA3_VERSION}'
    implementation 'androidx.media3:media3-effect:${MEDIA3_VERSION}'
    implementation 'androidx.media3:media3-common:${MEDIA3_VERSION}'
}
EOF
  fi
else
  echo "No Android app build file found" >&2
  exit 1
fi

echo "Patched $FILE"
python3 tool/patch_release.py

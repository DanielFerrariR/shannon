#!/usr/bin/env bash
# Run before archiving in Xcode (ADR-0009). Xcode doesn't read pubspec.yaml:
# it reads files Flutter generates, which keep the old version until a
# Flutter command rewrites them, so a bump followed straight by Product ›
# Archive ships the old number. This regenerates them from app/pubspec.yaml,
# makes sure both carry its version, and lines the generated Swift package's
# iOS platform up with the project's deployment target (left stale, an
# archive can fail on plugins that need a newer iOS).
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="$root/app"
flutter_dir="$app/ios/Flutter"
xcconfig="$flutter_dir/Generated.xcconfig"
export_env="$flutter_dir/flutter_export_environment.sh"
package="$flutter_dir/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage/Package.swift"
pbxproj="$app/ios/Runner.xcodeproj/project.pbxproj"

v=$(sed -n 's/^version: *\([0-9.]*+[0-9]*\) *$/\1/p' "$app/pubspec.yaml")
if [ -z "$v" ]; then
  echo "app/pubspec.yaml needs a version like 1.0.24+24" >&2
  exit 1
fi
name=${v%+*}
number=${v#*+}
echo "pubspec.yaml: $name ($number)"

(cd "$app" && flutter build ios --config-only --build-name "$name" --build-number "$number" >/dev/null)

# Flutter writes these, but force them so a stale file can't slip through.
for f in "$xcconfig" "$export_env"; do
  sed -i '' -E \
    -e "s/^(export \")?(FLUTTER_)?BUILD_NAME=[^\"]*/\1\2BUILD_NAME=$name/" \
    -e "s/^(export \")?(FLUTTER_)?BUILD_NUMBER=[^\"]*/\1\2BUILD_NUMBER=$number/" \
    "$f"
  grep -q "FLUTTER_BUILD_NAME=$name\"\?$" "$f" && grep -q "FLUTTER_BUILD_NUMBER=$number\"\?$" "$f" || {
    echo "${f#"$root"/} doesn't carry $name ($number)" >&2
    exit 1
  }
done

target=$(sed -n 's/.*IPHONEOS_DEPLOYMENT_TARGET = \([0-9.]*\);.*/\1/p' "$pbxproj" | head -1)
if [ -f "$package" ] && [ -n "$target" ]; then
  sed -i '' -E "s/\.iOS\(\"[0-9.]+\"\)/.iOS(\"$target\")/" "$package"
fi

echo "Xcode will build $name ($number). Archive: open app/ios/Runner.xcworkspace, then Product › Archive."

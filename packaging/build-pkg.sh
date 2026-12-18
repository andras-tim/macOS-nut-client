#!/bin/sh
# Build the installer package of a built NUTClient.app: the app under /Applications/Utilities (a menu bar helper, not
# a front app), its LaunchAgent (every GUI login), and a postinstall that restarts it in the console session.
#   build-pkg.sh <app> <output .pkg>
set -eu
app="$1"
out="$2"
here=$(cd "$(dirname "$0")" && pwd)
label=org.networkupstools.nutclient-app
bundle_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/root/Applications/Utilities" "$work/root/Library/LaunchAgents" "$work/scripts"
ditto "$app" "$work/root/Applications/Utilities/NUTClient.app"
cp "$here/launch-agent.plist" "$work/root/Library/LaunchAgents/$label.plist"
plutil -lint "$work/root/Library/LaunchAgents/$label.plist"
cp "$here/postinstall" "$work/scripts/postinstall"
chmod 755 "$work/scripts/postinstall"

# Installer moves a bundle to wherever it finds one with the same id ("relocation"): keep it at its own path.
pkgbuild --analyze --root "$work/root" "$work/component.plist"
plutil -replace 0.BundleIsRelocatable -bool NO "$work/component.plist"
# Installer also skips a bundle whose installed copy has a higher CFBundleShortVersionString (a stray local
# build "1.0" kept 0.8-tia.10 out): the package always installs its own version.
plutil -replace 0.BundleIsVersionChecked -bool NO "$work/component.plist"
pkgbuild --root "$work/root" --component-plist "$work/component.plist" --scripts "$work/scripts" \
    --identifier "$bundle_id" --version "$version" --install-location / "$out"
for f in ./Applications/Utilities/NUTClient.app "./Library/LaunchAgents/$label.plist"; do
    pkgutil --payload-files "$out" | grep -qxF "$f" || { echo "$out: $f is missing" >&2; exit 1; }
done
echo "built: $out"

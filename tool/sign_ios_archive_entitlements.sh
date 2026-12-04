#!/usr/bin/env bash
set -euo pipefail

archive="${1:?Usage: sign_ios_archive_entitlements.sh ARCHIVE EXPORT_OPTIONS EXPORT_PATH ENTITLEMENTS PROVISION_EXPORT_PATH ASC_KEY_PATH ASC_KEY_ID ASC_ISSUER_ID}"
export_options="${2:?}"
export_path="${3:?}"
entitlements="${4:?}"
provision_export_path="${5:?}"
asc_key_path="${6:?}"
asc_key_id="${7:?}"
asc_issuer_id="${8:?}"
: "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID}"

work="$(mktemp -d "${TMPDIR:-/tmp}/iqly-sign.XXXXXX")"
trap 'rm -rf "$work"' EXIT
provision_options="$work/ExportOptions.plist"
cat > "$provision_options" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>export</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
EOF

rm -rf "$provision_export_path"
xcodebuild -exportArchive \
  -archivePath "$archive" \
  -exportOptionsPlist "$provision_options" \
  -exportPath "$provision_export_path" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$asc_key_path" \
  -authenticationKeyID "$asc_key_id" \
  -authenticationKeyIssuerID "$asc_issuer_id"

identity_output="$(security find-identity -v -p codesigning)"
printf '%s\n' "$identity_output" >&2
identity="$(printf '%s\n' "$identity_output" | awk -F '"' '/Apple Distribution:/ {print $2; exit}')"
if [ -z "$identity" ]; then
  echo "::warning::No Apple Distribution identity is in the default keychain; using ad-hoc archive signing before Xcode re-signs during export" >&2
  identity="-"
fi

app="$archive/Products/Applications/Runner.app"
extension="$app/PlugIns/OneSignalNotificationServiceExtension.appex"
extension_entitlements="$(dirname "$entitlements")/../OneSignalNotificationServiceExtension/OneSignalNotificationServiceExtension.entitlements"
if [[ ! -d "$extension" ]]; then
  echo "::error::OneSignal Notification Service Extension is missing from the archive" >&2
  exit 1
fi
if [[ ! -f "$extension_entitlements" ]]; then
  echo "::error::OneSignal Notification Service Extension entitlements are missing" >&2
  exit 1
fi

# App Store profiles use production push, while debug builds keep development.
signing_entitlements="$work/Runner.entitlements"
sed 's#<string>development</string>#<string>production</string>#' "$entitlements" > "$signing_entitlements"
codesign --force --sign "$identity" --entitlements "$extension_entitlements" "$extension"
codesign --force --sign "$identity" --entitlements "$signing_entitlements" "$app"

rm -rf "$export_path"
xcodebuild -exportArchive \
  -archivePath "$archive" \
  -exportOptionsPlist "$export_options" \
  -exportPath "$export_path" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$asc_key_path" \
  -authenticationKeyID "$asc_key_id" \
  -authenticationKeyIssuerID "$asc_issuer_id"

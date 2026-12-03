#!/usr/bin/env bash
set -euo pipefail

app="${1:?Usage: check_ios_app_entitlements.sh /path/to/Runner.app}"
extension="$app/PlugIns/OneSignalNotificationServiceExtension.appex"
entitlements="$(mktemp "${TMPDIR:-/tmp}/iqly-entitlements.XXXXXX")"
extension_entitlements="$(mktemp "${TMPDIR:-/tmp}/iqly-extension-entitlements.XXXXXX")"
profile="$(mktemp "${TMPDIR:-/tmp}/iqly-profile.XXXXXX")"
signing="$(mktemp "${TMPDIR:-/tmp}/iqly-signing.XXXXXX")"
extension_signing="$(mktemp "${TMPDIR:-/tmp}/iqly-extension-signing.XXXXXX")"
trap 'rm -f "$entitlements" "$extension_entitlements" "$profile" "$signing" "$extension_signing"' EXIT

if [[ ! -d "$extension" ]]; then
  echo "::error::notification service extension is missing from the signed app" >&2
  exit 1
fi

if ! codesign --verify --strict --verbose=2 "$app"; then
  echo "::error::signed app failed signature verification" >&2
  exit 1
fi
if ! codesign --verify --strict --verbose=2 "$extension"; then
  echo "::error::notification service extension failed signature verification" >&2
  exit 1
fi

runner_app_group="$(plutil -extract OneSignal_app_groups_key raw -o - "$app/Info.plist" 2>/dev/null || true)"
extension_app_group="$(plutil -extract OneSignal_app_groups_key raw -o - "$extension/Info.plist" 2>/dev/null || true)"

codesign -d --entitlements :- "$app" > "$entitlements"
codesign -d --entitlements :- "$extension" > "$extension_entitlements"
security cms -D -i "$app/embedded.mobileprovision" > "$profile"
codesign -dv --verbose=4 "$app" > "$signing" 2>&1
codesign -dv --verbose=4 "$extension" > "$extension_signing" 2>&1

printf '\nSigned app entitlements:\n'
cat "$entitlements"
printf '\nNotification Service Extension entitlements:\n'
cat "$extension_entitlements"
printf '\nProvisioning profile entitlements:\n'
cat "$profile"
printf '\nApp signing identity:\n'
cat "$signing"
printf '\nNotification Service Extension signing identity:\n'
cat "$extension_signing"

if ! grep -Fq '<key>com.apple.developer.applesignin</key>' "$entitlements"; then
  echo "::error::signed app is missing com.apple.developer.applesignin" >&2
  exit 1
fi
if ! grep -Fq '<key>com.apple.developer.applesignin</key>' "$profile"; then
  echo "::error::provisioning profile is missing com.apple.developer.applesignin" >&2
  exit 1
fi
if ! grep -Fq '<key>aps-environment</key>' "$entitlements" || ! grep -Fq '<string>production</string>' "$entitlements"; then
  echo "::error::signed app is missing production push entitlement" >&2
  exit 1
fi
if ! grep -Fq '<key>com.apple.security.application-groups</key>' "$entitlements" || ! grep -Fq '<string>group.net.iqly.app</string>' "$entitlements"; then
  echo "::error::signed app is missing the iqly app group" >&2
  exit 1
fi
if ! grep -Fq '<key>aps-environment</key>' "$profile" || ! grep -Fq '<string>production</string>' "$profile"; then
  echo "::error::provisioning profile is missing production push entitlement" >&2
  exit 1
fi
if ! grep -Fq '<key>com.apple.security.application-groups</key>' "$profile" || ! grep -Fq '<string>group.net.iqly.app</string>' "$profile"; then
  echo "::error::provisioning profile is missing the iqly app group" >&2
  exit 1
fi
if ! grep -Fq 'Identifier=net.iqly.app' "$signing"; then
  echo "::error::expected identifier net.iqly.app in signed app" >&2
  exit 1
fi
if ! grep -Fq 'Authority=Apple Distribution' "$signing"; then
  echo "::error::signed app is not Apple Distribution signed" >&2
  exit 1
fi
if [[ "$runner_app_group" != "group.net.iqly.app" ]]; then
  echo "::error::Runner Info.plist is missing the OneSignal App Group declaration" >&2
  exit 1
fi
if [[ "$extension_app_group" != "group.net.iqly.app" ]]; then
  echo "::error::Notification Service Extension Info.plist is missing the OneSignal App Group declaration" >&2
  exit 1
fi
if ! grep -Fq '<key>com.apple.security.application-groups</key>' "$extension_entitlements" || ! grep -Fq '<string>group.net.iqly.app</string>' "$extension_entitlements"; then
  echo "::error::notification service extension is missing the iQLY App Group" >&2
  exit 1
fi
if ! grep -Fq 'Identifier=net.iqly.app.OneSignalNotificationServiceExtension' "$extension_signing"; then
  echo "::error::expected OneSignal Notification Service Extension identifier in signed extension" >&2
  exit 1
fi
if ! grep -Fq 'Authority=Apple Distribution' "$extension_signing"; then
  echo "::error::notification service extension is not Apple Distribution signed" >&2
  exit 1
fi

echo "PASS: signed app includes Apple Sign In, production push and the iQLY App Group; the embedded OneSignal extension is distribution signed with the same App Group"

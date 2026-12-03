#!/usr/bin/env bash
set -euo pipefail

app="${1:?Usage: check_ios_app_entitlements.sh /path/to/Runner.app}"
entitlements="$(mktemp "${TMPDIR:-/tmp}/iqly-entitlements.XXXXXX")"
profile="$(mktemp "${TMPDIR:-/tmp}/iqly-profile.XXXXXX")"
signing="$(mktemp "${TMPDIR:-/tmp}/iqly-signing.XXXXXX")"
trap 'rm -f "$entitlements" "$profile" "$signing"' EXIT

codesign -d --entitlements :- "$app" > "$entitlements"
security cms -D -i "$app/embedded.mobileprovision" > "$profile"
codesign -dv --verbose=4 "$app" > "$signing" 2>&1

printf '\nSigned app entitlements:\n'
cat "$entitlements"
printf '\nProvisioning profile entitlements:\n'
cat "$profile"
printf '\nSigning identity:\n'
cat "$signing"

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

echo "PASS: signed app and provisioning profile include Apple Sign In, production push and the iQLY App Group"

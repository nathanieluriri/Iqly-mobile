import argparse
import json
from pathlib import Path
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt


API_BASE = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = "net.iqly.app.OneSignalNotificationServiceExtension"
BUNDLE_NAME = "iQLY Notifications"


def request(method, path, token, body=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(
        API_BASE + path,
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as err:
        text = err.read().decode("utf-8", errors="replace")
        raise SystemExit(f"App Store Connect {err.code} on {path}: {text}") from err


def ensure_bundle_id(token, identifier, name):
    query = urllib.parse.urlencode({"filter[identifier]": identifier})
    payload = request("GET", f"/v1/bundleIds?{query}", token)
    existing = payload.get("data") or []
    if existing:
        return existing[0]["id"]

    payload = request(
        "POST",
        "/v1/bundleIds",
        token,
        {
            "data": {
                "type": "bundleIds",
                "attributes": {
                    "identifier": identifier,
                    "name": name,
                    "platform": "IOS",
                },
            }
        },
    )
    return payload["data"]["id"]


def ensure_app_groups_capability(token, bundle_id):
    payload = request(
        "GET",
        f"/v1/bundleIds/{bundle_id}/bundleIdCapabilities",
        token,
    )
    capabilities = payload.get("data") or []
    if any(
        capability.get("attributes", {}).get("capabilityType") == "APP_GROUPS"
        for capability in capabilities
    ):
        return

    request(
        "POST",
        "/v1/bundleIdCapabilities",
        token,
        {
            "data": {
                "type": "bundleIdCapabilities",
                "attributes": {"capabilityType": "APP_GROUPS"},
                "relationships": {
                    "bundleId": {
                        "data": {"type": "bundleIds", "id": bundle_id}
                    }
                },
            }
        },
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--key-path", required=True)
    parser.add_argument("--key-id", required=True)
    parser.add_argument("--issuer-id", required=True)
    args = parser.parse_args()

    private_key = Path(args.key_path).read_text(encoding="utf-8")
    now = int(time.time())
    token = jwt.encode(
        {
            "iss": args.issuer_id,
            "iat": now,
            "exp": now + 12 * 60,
            "aud": "appstoreconnect-v1",
        },
        private_key,
        algorithm="ES256",
        headers={"kid": args.key_id, "typ": "JWT"},
    )

    bundle_id = ensure_bundle_id(token, BUNDLE_ID, BUNDLE_NAME)
    ensure_app_groups_capability(token, bundle_id)
    print(f"bundle id ready: {BUNDLE_ID} ({bundle_id})")
    print("RESULT: App Groups is ENABLED on the OneSignal extension bundle id")
    print(
        "NOTE: associate group.net.iqly.app with this App ID once at "
        "https://developer.apple.com/account/resources/identifiers/list"
    )


if __name__ == "__main__":
    main()

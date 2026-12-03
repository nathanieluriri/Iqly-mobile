import argparse
import json
from pathlib import Path
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt


API_BASE = "https://api.appstoreconnect.apple.com"
PORTAL_API_BASE = "https://developer.apple.com/services-account/v1"
BUNDLE_ID = "net.iqly.app.OneSignalNotificationServiceExtension"
BUNDLE_NAME = "iQLY Notifications"
APP_GROUP_IDENTIFIER = "group.net.iqly.app"


def request(method, path, token, body=None, base_url=API_BASE):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(
        base_url + path,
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
        service = "Developer Portal" if base_url == PORTAL_API_BASE else "App Store Connect"
        raise SystemExit(f"{service} {err.code} on {path}: {text}") from err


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


def ensure_app_group_association(token, identifier, group_identifier):
    query = urllib.parse.urlencode({"filter[identifier]": identifier})
    payload = request(
        "GET",
        f"/bundleIds?{query}",
        token,
        base_url=PORTAL_API_BASE,
    )
    bundles = payload.get("data") or []
    bundle = next(
        (
            item
            for item in bundles
            if item.get("attributes", {}).get("identifier") == identifier
        ),
        None,
    )
    if bundle is None:
        raise SystemExit(f"Developer Portal has no App ID for {identifier}")

    query = urllib.parse.urlencode({"filter[identifier]": group_identifier})
    payload = request(
        "GET",
        f"/appGroups?{query}",
        token,
        base_url=PORTAL_API_BASE,
    )
    groups = payload.get("data") or []
    group = next(
        (
            item
            for item in groups
            if item.get("attributes", {}).get("identifier") == group_identifier
        ),
        None,
    )
    if group is None:
        raise SystemExit(
            f"App Group {group_identifier} is not registered. "
            "Open https://developer.apple.com/account/resources/identifiers/list, "
            f"edit {identifier}, enable App Groups, select {group_identifier}, "
            "and save."
        )

    bundle_id = bundle["id"]
    payload = request(
        "GET",
        f"/bundleIds/{bundle_id}",
        token,
        base_url=PORTAL_API_BASE,
    )
    detailed_bundle = payload["data"]
    capabilities = (
        detailed_bundle.get("relationships", {})
        .get("bundleIdCapabilities", {})
        .get("data", [])
    )
    app_groups_capability = next(
        (
            capability
            for capability in capabilities
            if capability.get("relationships", {})
            .get("capability", {})
            .get("data", {})
            .get("id")
            == "APP_GROUPS"
        ),
        None,
    )
    if app_groups_capability is None:
        raise SystemExit(
            f"App Groups is not enabled on {identifier}. Rerun the preflight."
        )

    associated_groups = app_groups_capability.setdefault("appGroups", {}).setdefault(
        "data", []
    )
    group_reference = {"type": "appGroups", "id": group["id"]}
    if group_reference in associated_groups:
        return

    associated_groups.append(group_reference)
    request(
        "PATCH",
        f"/bundleIds/{bundle_id}",
        token,
        {"data": detailed_bundle},
        base_url=PORTAL_API_BASE,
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
    ensure_app_group_association(token, BUNDLE_ID, APP_GROUP_IDENTIFIER)
    print(
        "RESULT: App Group "
        f"{APP_GROUP_IDENTIFIER} is associated with the OneSignal extension bundle id"
    )


if __name__ == "__main__":
    main()

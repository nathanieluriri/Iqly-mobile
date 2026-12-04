import io
from pathlib import Path
import unittest
import urllib.error
from unittest.mock import call, patch

from tool import ensure_ios_extension_bundle as extension_bundle
from tool.ensure_ios_extension_bundle import (
    BUNDLE_ID,
    BUNDLE_NAME,
    ensure_app_groups_capability,
    ensure_bundle_id,
    request,
)


class EnsureIosExtensionBundleTest(unittest.TestCase):
    @patch("tool.ensure_ios_extension_bundle.request")
    def test_existing_bundle_and_capability_are_not_recreated(self, request_mock):
        request_mock.side_effect = [
            {"data": [{"id": "BUNDLE_ID"}]},
            {"data": [{"attributes": {"capabilityType": "APP_GROUPS"}}]},
        ]

        bundle_id = ensure_bundle_id("TOKEN", BUNDLE_ID, BUNDLE_NAME)
        ensure_app_groups_capability("TOKEN", bundle_id)

        self.assertEqual(request_mock.call_count, 2)
        first = request_mock.call_args_list[0]
        self.assertEqual(first.args[0], "GET")
        self.assertIn("filter%5Bidentifier%5D=", first.args[1])
        self.assertEqual(
            request_mock.call_args_list[1],
            call("GET", "/v1/bundleIds/BUNDLE_ID/bundleIdCapabilities", "TOKEN"),
        )

    @patch("tool.ensure_ios_extension_bundle.request")
    def test_missing_bundle_is_registered_before_capability_is_enabled(
        self, request_mock
    ):
        request_mock.side_effect = [
            {"data": []},
            {"data": {"id": "BUNDLE_ID"}},
            {"data": []},
            {"data": {"id": "CAPABILITY_ID"}},
        ]

        bundle_id = ensure_bundle_id("TOKEN", BUNDLE_ID, BUNDLE_NAME)
        ensure_app_groups_capability("TOKEN", bundle_id)

        self.assertEqual(bundle_id, "BUNDLE_ID")
        self.assertEqual(
            request_mock.call_args_list[1],
            call(
                "POST",
                "/v1/bundleIds",
                "TOKEN",
                {
                    "data": {
                        "type": "bundleIds",
                        "attributes": {
                            "identifier": BUNDLE_ID,
                            "name": BUNDLE_NAME,
                            "platform": "IOS",
                        },
                    }
                },
            ),
        )
        self.assertEqual(
            request_mock.call_args_list[3],
            call(
                "POST",
                "/v1/bundleIdCapabilities",
                "TOKEN",
                {
                    "data": {
                        "type": "bundleIdCapabilities",
                        "attributes": {"capabilityType": "APP_GROUPS"},
                        "relationships": {
                            "bundleId": {
                                "data": {"type": "bundleIds", "id": "BUNDLE_ID"}
                            }
                        },
                    }
                },
            ),
        )

    @patch("tool.ensure_ios_extension_bundle.request")
    def test_existing_bundle_gets_missing_app_groups_capability(self, request_mock):
        request_mock.side_effect = [
            {"data": [{"id": "BUNDLE_ID"}]},
            {"data": []},
            {"data": {"id": "CAPABILITY_ID"}},
        ]

        bundle_id = ensure_bundle_id("TOKEN", BUNDLE_ID, BUNDLE_NAME)
        ensure_app_groups_capability("TOKEN", bundle_id)

        self.assertEqual(request_mock.call_count, 3)
        self.assertEqual(request_mock.call_args_list[2].args[0], "POST")
        self.assertEqual(request_mock.call_args_list[2].args[1], "/v1/bundleIdCapabilities")

    def test_preflight_avoids_the_authenticated_developer_portal(self):
        source = Path(extension_bundle.__file__).read_text(encoding="utf-8")
        self.assertNotIn("services-account", source)
        self.assertFalse(hasattr(extension_bundle, "PORTAL_API_BASE"))

    @patch("urllib.request.urlopen")
    def test_http_errors_include_status_and_response_body(self, urlopen):
        error = urllib.error.HTTPError(
            "https://api.appstoreconnect.apple.com/v1/bundleIds",
            403,
            "Forbidden",
            {},
            io.BytesIO(b'{"errors":[{"detail":"missing role"}]}'),
        )
        urlopen.side_effect = error

        with self.assertRaises(SystemExit) as raised:
            request("GET", "/v1/bundleIds", "TOKEN")

        self.assertIn("App Store Connect 403", str(raised.exception))
        self.assertIn("missing role", str(raised.exception))


if __name__ == "__main__":
    unittest.main()

import copy
import io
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

    @patch("tool.ensure_ios_extension_bundle.request")
    def test_existing_app_group_association_is_not_recreated(self, request_mock):
        request_mock.side_effect = [
            {
                "data": [
                    {
                        "id": "PORTAL_BUNDLE_ID",
                        "attributes": {"identifier": BUNDLE_ID},
                    }
                ]
            },
            {
                "data": [
                    {
                        "id": "APP_GROUP_RESOURCE_ID",
                        "attributes": {"identifier": "group.net.iqly.app"},
                    }
                ]
            },
            {
                "data": {
                    "type": "bundleIds",
                    "id": "PORTAL_BUNDLE_ID",
                    "attributes": {"identifier": BUNDLE_ID},
                    "relationships": {
                        "bundleIdCapabilities": {
                            "data": [
                                {
                                    "type": "bundleIdCapabilities",
                                    "relationships": {
                                        "capability": {
                                            "data": {
                                                "type": "capabilities",
                                                "id": "APP_GROUPS",
                                            }
                                        }
                                    },
                                    "appGroups": {
                                        "data": [
                                            {
                                                "type": "appGroups",
                                                "id": "APP_GROUP_RESOURCE_ID",
                                            }
                                        ]
                                    },
                                }
                            ]
                        }
                    },
                }
            },
        ]

        extension_bundle.ensure_app_group_association(
            "TOKEN", BUNDLE_ID, "group.net.iqly.app"
        )

        self.assertEqual(request_mock.call_count, 3)
        self.assertEqual(
            request_mock.call_args_list[-1].args[:2],
            ("GET", "/bundleIds/PORTAL_BUNDLE_ID"),
        )

    @patch("tool.ensure_ios_extension_bundle.request")
    def test_missing_app_group_association_is_added_without_removing_groups(
        self, request_mock
    ):
        bundle = {
            "type": "bundleIds",
            "id": "PORTAL_BUNDLE_ID",
            "attributes": {"identifier": BUNDLE_ID},
            "relationships": {
                "bundleIdCapabilities": {
                    "data": [
                        {
                            "type": "bundleIdCapabilities",
                            "id": "CAPABILITY_ID",
                            "attributes": {"enabled": True, "settings": []},
                            "relationships": {
                                "capability": {
                                    "data": {
                                        "type": "capabilities",
                                        "id": "APP_GROUPS",
                                    }
                                }
                            },
                            "appGroups": {
                                "data": [
                                    {
                                        "type": "appGroups",
                                        "id": "EXISTING_GROUP_RESOURCE_ID",
                                    }
                                ]
                            },
                        }
                    ]
                }
            },
        }
        request_mock.side_effect = [
            {
                "data": [
                    {
                        "id": "PORTAL_BUNDLE_ID",
                        "attributes": {"identifier": BUNDLE_ID},
                    }
                ]
            },
            {
                "data": [
                    {
                        "id": "APP_GROUP_RESOURCE_ID",
                        "attributes": {"identifier": "group.net.iqly.app"},
                    }
                ]
            },
            {"data": copy.deepcopy(bundle)},
            {"data": copy.deepcopy(bundle)},
        ]

        extension_bundle.ensure_app_group_association(
            "TOKEN", BUNDLE_ID, "group.net.iqly.app"
        )

        expected_bundle = copy.deepcopy(bundle)
        expected_groups = expected_bundle["relationships"]["bundleIdCapabilities"][
            "data"
        ][0]["appGroups"]["data"]
        expected_groups.append(
            {"type": "appGroups", "id": "APP_GROUP_RESOURCE_ID"}
        )
        self.assertEqual(request_mock.call_count, 4)
        self.assertEqual(
            request_mock.call_args_list[-1],
            call(
                "PATCH",
                "/bundleIds/PORTAL_BUNDLE_ID",
                "TOKEN",
                {"data": expected_bundle},
                base_url=extension_bundle.PORTAL_API_BASE,
            ),
        )

    @patch("tool.ensure_ios_extension_bundle.request")
    def test_missing_app_group_fails_with_manual_portal_steps(self, request_mock):
        request_mock.side_effect = [
            {
                "data": [
                    {
                        "id": "PORTAL_BUNDLE_ID",
                        "attributes": {"identifier": BUNDLE_ID},
                    }
                ]
            },
            {"data": []},
        ]

        with self.assertRaises(SystemExit) as raised:
            extension_bundle.ensure_app_group_association(
                "TOKEN", BUNDLE_ID, "group.net.iqly.app"
            )

        message = str(raised.exception)
        self.assertIn("group.net.iqly.app", message)
        self.assertIn(BUNDLE_ID, message)
        self.assertIn("developer.apple.com", message)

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

import plistlib
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]
IOS = ROOT / "ios"
EXTENSION = IOS / "OneSignalNotificationServiceExtension"
APP_GROUP = "group.net.iqly.app"


class IosOneSignalNativeTest(unittest.TestCase):
    def read_plist(self, path):
        with path.open("rb") as file:
            return plistlib.load(file)

    def test_runner_declares_the_custom_onesignal_app_group(self):
        info = self.read_plist(IOS / "Runner" / "Info.plist")
        self.assertEqual(info.get("OneSignal_app_groups_key"), APP_GROUP)

    def test_notification_service_extension_declares_the_same_app_group(self):
        info = self.read_plist(EXTENSION / "Info.plist")
        self.assertEqual(info.get("OneSignal_app_groups_key"), APP_GROUP)
        self.assertEqual(info.get("CFBundlePackageType"), "XPC!")

    def test_notification_service_extension_has_the_app_group_entitlement(self):
        entitlements = self.read_plist(
            EXTENSION / "OneSignalNotificationServiceExtension.entitlements"
        )
        self.assertIn(
            APP_GROUP,
            entitlements["com.apple.security.application-groups"],
        )

    def test_notification_service_uses_the_onesignal_extension_sdk(self):
        source = (EXTENSION / "NotificationService.swift").read_text(
            encoding="utf-8"
        )
        self.assertIn("import OneSignalExtension", source)
        self.assertIn(
            "request.content.mutableCopy() as? UNMutableNotificationContent",
            source,
        )
        self.assertIn("didReceiveNotificationExtensionRequest", source)
        self.assertIn("serviceExtensionTimeWillExpireRequest", source)

    def test_xcode_project_embeds_the_notification_service_extension(self):
        project = (IOS / "Runner.xcodeproj" / "project.pbxproj").read_text(
            encoding="utf-8"
        )
        self.assertIn("OneSignalNotificationServiceExtension.appex", project)
        self.assertIn("com.apple.product-type.app-extension", project)
        self.assertIn("net.iqly.app.OneSignalNotificationServiceExtension", project)
        self.assertIn("PBXCopyFilesBuildPhase", project)
        self.assertIn("Embed App Extensions", project)
        self.assertIn("OneSignalExtension", project)


if __name__ == "__main__":
    unittest.main()

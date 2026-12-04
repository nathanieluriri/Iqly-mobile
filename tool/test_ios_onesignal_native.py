import plistlib
from pathlib import Path
import re
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
IOS = ROOT / "ios"
EXTENSION = IOS / "OneSignalNotificationServiceExtension"
APP_GROUP = "group.net.iqly.app"
WORKFLOWS = (
    (ROOT / ".github" / "workflows" / "check-ios-apple-signin-ipa.yml", "check"),
    (ROOT / ".github" / "workflows" / "shorebird-release-ios.yml", "release"),
)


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

    def test_runner_embeds_extensions_before_the_flutter_run_script(self):
        project = (IOS / "Runner.xcodeproj" / "project.pbxproj").read_text(
            encoding="utf-8"
        )
        runner = re.search(
            r"97C146ED1CF9000F007C117D /\* Runner \*/ = \{(.*?)\n\t\t\};",
            project,
            re.DOTALL,
        )
        self.assertIsNotNone(runner)
        phases = re.search(
            r"buildPhases = \((.*?)\);", runner.group(1), re.DOTALL
        )
        self.assertIsNotNone(phases)
        names = re.findall(r"/\* (.*?) \*/", phases.group(1))
        self.assertIn("Embed App Extensions", names)
        self.assertIn("Run Script", names)
        self.assertLess(
            names.index("Embed App Extensions"), names.index("Run Script")
        )

    def test_macos_workflows_register_the_extension_bundle_before_building(self):
        build_markers = {
            "check": "flutter build ipa",
            "release": "shorebird release ios",
        }
        for path, job_name in WORKFLOWS:
            with self.subTest(workflow=path.name):
                workflow = yaml.load(
                    path.read_text(encoding="utf-8"), Loader=yaml.BaseLoader
                )
                steps = workflow["jobs"][job_name]["steps"]
                registration = next(
                    index
                    for index, step in enumerate(steps)
                    if step.get("name")
                    == "Register the OneSignal extension bundle ID"
                )
                build = next(
                    index
                    for index, step in enumerate(steps)
                    if build_markers[job_name]
                    in f"{step.get('uses', '')}\n{step.get('run', '')}"
                )
                self.assertLess(registration, build)

    def test_macos_workflows_install_python_dependencies_in_a_virtualenv(self):
        for path, job_name in WORKFLOWS:
            with self.subTest(workflow=path.name):
                workflow = yaml.load(
                    path.read_text(encoding="utf-8"), Loader=yaml.BaseLoader
                )
                steps = workflow["jobs"][job_name]["steps"]
                registration = next(
                    step
                    for step in steps
                    if step.get("name")
                    == "Register the OneSignal extension bundle ID"
                )
                script = registration["run"]
                self.assertIn(
                    'python3 -m venv "$RUNNER_TEMP/asc-venv"', script
                )
                self.assertIn(
                    'source "$RUNNER_TEMP/asc-venv/bin/activate"', script
                )
                self.assertIn("python -m pip install", script)
                self.assertIn(
                    "python tool/ensure_ios_extension_bundle.py", script
                )
                self.assertNotIn("python3 -m pip install", script)


if __name__ == "__main__":
    unittest.main()

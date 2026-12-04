import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tool" / "check_ios_app_entitlements.sh"
GIT_BASH = Path(r"C:\Program Files\Git\bin\bash.exe")
BASH = str(GIT_BASH) if GIT_BASH.exists() else "bash"
APP_GROUP = "group.net.iqly.app"

APPLE_SIGNIN_ENTITLEMENT = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>aps-environment</key>
    <string>production</string>
    <key>com.apple.developer.applesignin</key>
    <array>
        <string>Default</string>
    </array>
    <key>com.apple.security.application-groups</key>
    <array>
        <string>group.net.iqly.app</string>
    </array>
</dict>
</plist>
"""

NO_PUSH_ENTITLEMENT = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>com.apple.developer.applesignin</key>
    <array>
        <string>Default</string>
    </array>
    <key>com.apple.security.application-groups</key>
    <array>
        <string>group.net.iqly.app</string>
    </array>
</dict>
</plist>
"""

NO_APP_GROUP_ENTITLEMENT = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>aps-environment</key>
    <string>production</string>
    <key>com.apple.developer.applesignin</key>
    <array>
        <string>Default</string>
    </array>
</dict>
</plist>
"""

NO_APPLE_SIGNIN_ENTITLEMENT = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict />
</plist>
"""

EXTENSION_ENTITLEMENT = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>application-identifier</key>
    <string>TEAMID.net.iqly.app.OneSignalNotificationServiceExtension</string>
    <key>com.apple.security.application-groups</key>
    <array>
        <string>group.net.iqly.app</string>
    </array>
    <key>get-task-allow</key>
    <false/>
</dict>
</plist>
"""

EXTENSION_WITHOUT_APP_GROUP = EXTENSION_ENTITLEMENT.replace(
    "    <key>com.apple.security.application-groups</key>\n"
    "    <array>\n"
    "        <string>group.net.iqly.app</string>\n"
    "    </array>\n",
    "",
)

PROFILE_WITH_APPLE_SIGNIN = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>Entitlements</key>
    <dict>
        <key>aps-environment</key>
        <string>production</string>
        <key>com.apple.developer.applesignin</key>
        <array>
            <string>Default</string>
        </array>
        <key>com.apple.security.application-groups</key>
        <array>
            <string>group.net.iqly.app</string>
        </array>
    </dict>
    <key>application-identifier</key>
    <string>TEAMID.net.iqly.app</string>
</dict>
</plist>
"""

PROFILE_WITHOUT_APPLE_SIGNIN = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>Entitlements</key>
    <dict />
    <key>application-identifier</key>
    <string>TEAMID.net.iqly.app</string>
</dict>
</plist>
"""

PROFILE_WITHOUT_PUSH = PROFILE_WITH_APPLE_SIGNIN.replace(
    "        <key>aps-environment</key>\n        <string>production</string>\n", ""
)
PROFILE_WITHOUT_APP_GROUP = PROFILE_WITH_APPLE_SIGNIN.replace(
    "        <key>com.apple.security.application-groups</key>\n"
    "        <array>\n"
    "            <string>group.net.iqly.app</string>\n"
    "        </array>\n",
    "",
)


class IosAppEntitlementsTest(unittest.TestCase):
    def run_checker(
        self,
        entitlements,
        profile,
        identifier="net.iqly.app",
        with_extension=True,
        runner_app_group=APP_GROUP,
        extension_app_group=APP_GROUP,
        extension_entitlements=EXTENSION_ENTITLEMENT,
        app_signature_valid=True,
        extension_signature_valid=True,
        app_authority="Apple Distribution",
        extension_authority="Apple Distribution",
    ):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            app = root / "Runner.app"
            app.mkdir()
            (app / "embedded.mobileprovision").write_text(
                "provisioning profile", encoding="utf-8"
            )
            (app / "Info.plist").write_text(
                "<plist><dict></dict></plist>", encoding="utf-8"
            )
            extension = (
                app / "PlugIns" / "OneSignalNotificationServiceExtension.appex"
            )
            if with_extension:
                extension.mkdir(parents=True)
                (extension / "Info.plist").write_text(
                    "<plist><dict></dict></plist>", encoding="utf-8"
                )

            bin_dir = root / "bin"
            bin_dir.mkdir()
            entitlements_path = root / "entitlements.plist"
            extension_entitlements_path = root / "extension-entitlements.plist"
            profile_path = root / "profile.plist"
            entitlements_path.write_text(entitlements, encoding="utf-8")
            extension_entitlements_path.write_text(
                extension_entitlements, encoding="utf-8"
            )
            profile_path.write_text(profile, encoding="utf-8")

            codesign = bin_dir / "codesign"
            codesign.write_text(
                "#!/usr/bin/env bash\n"
                "target=\"${@: -1}\"\n"
                "if [[ \"$1\" == \"--verify\" ]]; then\n"
                "  if [[ \"$target\" == *OneSignalNotificationServiceExtension.appex ]]; then\n"
                "    [[ \"$FAKE_EXTENSION_SIGNATURE_VALID\" == \"1\" ]]\n"
                "  else\n"
                "    [[ \"$FAKE_APP_SIGNATURE_VALID\" == \"1\" ]]\n"
                "  fi\n"
                "elif [[ \"$target\" == *OneSignalNotificationServiceExtension.appex ]]; then\n"
                "  if [[ \"$1\" == \"-d\" && \"$2\" == \"--entitlements\" ]]; then\n"
                "    cat \"$FAKE_EXTENSION_ENTITLEMENTS\"\n"
                "  elif [[ \"$1\" == \"-dv\" ]]; then\n"
                "    echo \"Identifier=$FAKE_EXTENSION_IDENTIFIER\"\n"
                "    echo \"Authority=$FAKE_EXTENSION_AUTHORITY\"\n"
                "  else\n"
                "    exit 2\n"
                "  fi\n"
                "elif [[ \"$1\" == \"-d\" && \"$2\" == \"--entitlements\" ]]; then\n"
                "  cat \"$FAKE_ENTITLEMENTS\"\n"
                "elif [[ \"$1\" == \"-dv\" ]]; then\n"
                "  echo \"Identifier=$FAKE_IDENTIFIER\"\n"
                "  echo \"Authority=$FAKE_APP_AUTHORITY\"\n"
                "else\n"
                "  exit 2\n"
                "fi\n",
                encoding="utf-8",
            )
            security = bin_dir / "security"
            security.write_text(
                '#!/usr/bin/env bash\ncat "$FAKE_PROFILE"\n',
                encoding="utf-8",
            )
            plutil = bin_dir / "plutil"
            plutil.write_text(
                "#!/usr/bin/env bash\n"
                "if [[ \"${@: -1}\" == *OneSignalNotificationServiceExtension.appex/* ]]; then\n"
                "  echo \"$FAKE_EXTENSION_APP_GROUP\"\n"
                "else\n"
                "  echo \"$FAKE_RUNNER_APP_GROUP\"\n"
                "fi\n",
                encoding="utf-8",
            )
            codesign.chmod(0o755)
            security.chmod(0o755)
            plutil.chmod(0o755)

            env = os.environ.copy()
            env.update(
                {
                    "PATH": str(bin_dir) + os.pathsep + env["PATH"],
                    "FAKE_ENTITLEMENTS": str(entitlements_path),
                    "FAKE_EXTENSION_ENTITLEMENTS": str(extension_entitlements_path),
                    "FAKE_PROFILE": str(profile_path),
                    "FAKE_IDENTIFIER": identifier,
                    "FAKE_EXTENSION_IDENTIFIER": identifier
                    + ".OneSignalNotificationServiceExtension",
                    "FAKE_RUNNER_APP_GROUP": runner_app_group,
                    "FAKE_EXTENSION_APP_GROUP": extension_app_group,
                    "FAKE_APP_SIGNATURE_VALID": "1"
                    if app_signature_valid
                    else "0",
                    "FAKE_EXTENSION_SIGNATURE_VALID": "1"
                    if extension_signature_valid
                    else "0",
                    "FAKE_APP_AUTHORITY": app_authority,
                    "FAKE_EXTENSION_AUTHORITY": extension_authority,
                }
            )
            return subprocess.run(
                [BASH, str(SCRIPT), str(app)],
                env=env,
                capture_output=True,
                text=True,
            )

    def test_passes_when_signed_app_and_profile_include_apple_signin(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT, PROFILE_WITH_APPLE_SIGNIN
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("PASS", result.stdout)

    def test_fails_when_signed_app_lacks_apple_signin(self):
        result = self.run_checker(
            NO_APPLE_SIGNIN_ENTITLEMENT, PROFILE_WITH_APPLE_SIGNIN
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "signed app is missing com.apple.developer.applesignin",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_signed_app_lacks_production_push(self):
        result = self.run_checker(NO_PUSH_ENTITLEMENT, PROFILE_WITH_APPLE_SIGNIN)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "signed app is missing production push entitlement",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_signed_app_lacks_app_group(self):
        result = self.run_checker(
            NO_APP_GROUP_ENTITLEMENT, PROFILE_WITH_APPLE_SIGNIN
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "signed app is missing the iqly app group",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_profile_lacks_apple_signin(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT, PROFILE_WITHOUT_APPLE_SIGNIN
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "provisioning profile is missing com.apple.developer.applesignin",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_profile_lacks_production_push(self):
        result = self.run_checker(APPLE_SIGNIN_ENTITLEMENT, PROFILE_WITHOUT_PUSH)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "provisioning profile is missing production push entitlement",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_profile_lacks_app_group(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT, PROFILE_WITHOUT_APP_GROUP
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "provisioning profile is missing the iqly app group",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_notification_service_extension_is_missing(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            with_extension=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "notification service extension is missing",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_runner_info_plist_lacks_onesignal_app_group(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            runner_app_group="",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "runner info.plist is missing the onesignal app group",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_extension_info_plist_lacks_onesignal_app_group(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            extension_app_group="",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "notification service extension info.plist is missing the onesignal app group",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_extension_lacks_the_iqly_app_group(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            extension_entitlements=EXTENSION_WITHOUT_APP_GROUP,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "notification service extension is missing the iqly app group",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_signed_app_uses_another_bundle_id(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            identifier="net.example.other",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "expected identifier net.iqly.app", (result.stdout + result.stderr).lower()
        )

    def test_fails_when_the_app_signature_is_invalid(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            app_signature_valid=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "signed app failed signature verification",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_the_extension_signature_is_invalid(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            extension_signature_valid=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "notification service extension failed signature verification",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_the_app_is_not_distribution_signed(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            app_authority="Apple Development",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "signed app is not apple distribution signed",
            (result.stdout + result.stderr).lower(),
        )

    def test_fails_when_the_extension_is_not_distribution_signed(self):
        result = self.run_checker(
            APPLE_SIGNIN_ENTITLEMENT,
            PROFILE_WITH_APPLE_SIGNIN,
            extension_authority="Apple Development",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "notification service extension is not apple distribution signed",
            (result.stdout + result.stderr).lower(),
        )


if __name__ == "__main__":
    unittest.main()

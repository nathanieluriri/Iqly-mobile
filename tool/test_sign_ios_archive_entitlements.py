import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "tool" / "sign_ios_archive_entitlements.sh"
GIT_BASH = Path(r"C:\Program Files\Git\bin\bash.exe")
BASH = str(GIT_BASH) if GIT_BASH.exists() else "bash"


class IosArchiveEntitlementsSigningTest(unittest.TestCase):
    def run_signer(self, identities=None, xcode_fail=False):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            archive = root / "Runner.xcarchive"
            app = archive / "Products" / "Applications" / "Runner.app"
            app.mkdir(parents=True)
            extension = (
                app
                / "PlugIns"
                / "OneSignalNotificationServiceExtension.appex"
            )
            extension.mkdir(parents=True)
            entitlements = root / "Runner" / "Runner.entitlements"
            entitlements.parent.mkdir()
            extension_entitlements = (
                root
                / "OneSignalNotificationServiceExtension"
                / "OneSignalNotificationServiceExtension.entitlements"
            )
            extension_entitlements.parent.mkdir()
            entitlements.write_text(
                "<plist><dict><key>aps-environment</key>"
                "<string>development</string></dict></plist>",
                encoding="utf-8",
            )
            extension_entitlements.write_text(
                "<plist><dict><key>com.apple.security.application-groups</key>"
                "<array><string>group.net.iqly.app</string></array></dict></plist>",
                encoding="utf-8",
            )
            signed_entitlements = root / "signed-entitlements.plist"
            signed_extension_entitlements = (
                root / "signed-extension-entitlements.plist"
            )
            export_options = root / "ExportOptions.plist"
            export_options.write_text("export options", encoding="utf-8")
            export_path = root / "ipa"
            provision_export_path = root / "provision-ipa"

            bin_dir = root / "bin"
            bin_dir.mkdir()
            log = root / "commands.log"
            xcodebuild = bin_dir / "xcodebuild"
            xcodebuild.write_text(
                '#!/usr/bin/env bash\n'
                'printf "xcodebuild %s\\n" "$*" >> "$FAKE_LOG"\n'
                'if [[ "$FAKE_XCODE_FAIL" == "1" ]]; then exit 42; fi\n',
                encoding="utf-8",
            )
            security = bin_dir / "security"
            security.write_text(
                '#!/usr/bin/env bash\n'
                'printf "security %s\\n" "$*" >> "$FAKE_LOG"\n'
                'if [[ "$FAKE_IDENTITIES" == "none" ]]; then\n'
                '  echo "  0 valid identities found"\n'
                'elif [[ "$FAKE_IDENTITIES" == "lowercase" ]]; then\n'
                '  echo \'  1) abcdef  "Apple Distribution: IQLY GLOBAL LTD (W59KXW4H89)"\'\n'
                'else\n'
                '  echo \'  1) ABCDEF "Apple Distribution: IQLY GLOBAL LTD (W59KXW4H89)"\'\n'
                'fi\n',
                encoding="utf-8",
            )
            codesign = bin_dir / "codesign"
            codesign.write_text(
                '#!/usr/bin/env bash\n'
                'printf "codesign %s\\n" "$*" >> "$FAKE_LOG"\n'
                'args=("$@")\n'
                'target="${args[${#args[@]}-1]}"\n'
                'for ((i=0; i<${#args[@]}; i++)); do\n'
                '  if [[ "${args[$i]}" == "--entitlements" ]]; then\n'
                '    if [[ "$target" == *OneSignalNotificationServiceExtension.appex ]]; then\n'
                '      cp "${args[$i+1]}" "$FAKE_SIGNED_EXTENSION_ENTITLEMENTS"\n'
                '    else\n'
                '      cp "${args[$i+1]}" "$FAKE_SIGNED_ENTITLEMENTS"\n'
                '    fi\n'
                '  fi\n'
                'done\n',
                encoding="utf-8",
            )
            for command in (xcodebuild, security, codesign):
                command.chmod(0o755)

            env = os.environ.copy()
            env.update(
                {
                    "PATH": str(bin_dir) + os.pathsep + env["PATH"],
                    "APPLE_TEAM_ID": "W59KXW4H89",
                    "FAKE_LOG": str(log),
                    "FAKE_IDENTITIES": identities or "default",
                    "FAKE_XCODE_FAIL": "1" if xcode_fail else "0",
                    "FAKE_SIGNED_ENTITLEMENTS": str(signed_entitlements),
                    "FAKE_SIGNED_EXTENSION_ENTITLEMENTS": str(
                        signed_extension_entitlements
                    ),
                }
            )
            result = subprocess.run(
                [
                    BASH,
                    str(SCRIPT),
                    str(archive),
                    str(export_options),
                    str(export_path),
                    str(entitlements),
                    str(provision_export_path),
                    str(root / "AuthKey_KEYID.p8"),
                    "KEYID",
                    "ISSUERID",
                ],
                env=env,
                capture_output=True,
                text=True,
            )
            commands = log.read_text(encoding="utf-8") if log.exists() else ""
            signed = (
                signed_entitlements.read_text(encoding="utf-8")
                if signed_entitlements.exists()
                else ""
            )
            signed_extension = (
                signed_extension_entitlements.read_text(encoding="utf-8")
                if signed_extension_entitlements.exists()
                else ""
            )
            return result, commands, signed, signed_extension

    def test_provisions_then_signs_archive_before_final_export(self):
        result, commands, _, _ = self.run_signer()
        self.assertEqual(result.returncode, 0, result.stderr)
        lines = commands.splitlines()
        self.assertEqual(len(lines), 5, commands)
        self.assertTrue(lines[0].startswith("xcodebuild "), commands)
        self.assertIn("-exportPath", lines[0])
        self.assertTrue(lines[1].startswith("security find-identity"), commands)
        self.assertTrue(lines[2].startswith("codesign "), commands)
        self.assertIn("OneSignalNotificationServiceExtension.appex", lines[2])
        self.assertIn("--entitlements", lines[2])
        self.assertTrue(lines[3].startswith("codesign "), commands)
        self.assertIn("Runner.app", lines[3])
        self.assertIn("--entitlements", lines[3])
        self.assertTrue(lines[4].startswith("xcodebuild "), commands)
        self.assertIn("ExportOptions.plist", lines[4])
        self.assertIn("-allowProvisioningUpdates", lines[4])

    def test_extracts_distribution_identity_with_lowercase_hash_and_spacing(self):
        result, commands, _, _ = self.run_signer(identities="lowercase")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(
            "--sign Apple Distribution: IQLY GLOBAL LTD (W59KXW4H89)",
            commands,
        )

    def test_release_signing_uses_production_push_environment(self):
        result, _, signed, signed_extension = self.run_signer()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<string>production</string>", signed)
        self.assertNotIn("<string>development</string>", signed)
        self.assertIn("<string>group.net.iqly.app</string>", signed_extension)

    def test_uses_ad_hoc_signing_when_no_distribution_identity_exists(self):
        result, commands, signed, signed_extension = self.run_signer(
            identities="none"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<string>production</string>", signed)
        self.assertIn("<string>group.net.iqly.app</string>", signed_extension)
        self.assertEqual(len(commands.splitlines()), 5, commands)
        self.assertTrue(commands.splitlines()[2].startswith("codesign "), commands)
        self.assertIn("--sign -", commands.splitlines()[2])
        self.assertTrue(commands.splitlines()[3].startswith("codesign "), commands)
        self.assertIn("--sign -", commands.splitlines()[3])
        self.assertTrue(commands.splitlines()[4].startswith("xcodebuild "), commands)

    def test_stops_when_provisioning_export_fails(self):
        result, commands, _, _ = self.run_signer(xcode_fail=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(commands.splitlines()), 1, commands)
        self.assertFalse(any(line.startswith("codesign ") for line in commands.splitlines()))


if __name__ == "__main__":
    unittest.main()

"""Offline tests for the Windows release boundaries. No token or network needed."""

import errno
import io
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "packaging/windows"))
import release
import sign


class WindowsRelease(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.work = Path(tmp.name)

    def test_exact_inputs(self):
        archive = self.work / "input.zip"
        with ZipFile(archive, "w") as z:
            for name in release.FILES:
                z.writestr(name, name)
            z.writestr("../outside", "extra")
        with self.assertRaises(SystemExit):
            release.extract(archive, self.work, release.FILES)
        self.assertEqual(list(self.work.iterdir()), [archive])

    def test_names_for_both_arches(self):
        self.assertEqual(
            release.names("0.4.2", "x64"),
            ("Tugpgp-0.4.2-x64-Setup.exe", "tugpgp-0.4.2-windows-x86_64.zip"),
        )
        self.assertEqual(
            release.names("0.4.2", "arm64"),
            ("Tugpgp-0.4.2-arm64-Setup.exe", "tugpgp-0.4.2-windows-aarch64.zip"),
        )

    def test_extract_local_nested_github_artifact_zip(self):
        in_dir = self.work / "downloads"
        out_dir = self.work / "extracted"
        in_dir.mkdir()
        out_dir.mkdir()
        art = release.artifact_name("arm64")
        inner = io.BytesIO()
        with ZipFile(inner, "w") as z:
            for name in release.FILES:
                z.writestr(name, f"payload-{name}")
        with ZipFile(in_dir / f"{art}.zip", "w") as z:
            z.writestr(f"{art}.zip", inner.getvalue())
        release.extract_local_input(in_dir, "arm64", out_dir)
        for name in release.FILES:
            self.assertEqual((out_dir / name).read_text(), f"payload-{name}")

    def test_extract_local_direct_zip(self):
        in_dir = self.work / "downloads"
        out_dir = self.work / "extracted"
        in_dir.mkdir()
        out_dir.mkdir()
        art = release.artifact_name("x64")
        with ZipFile(in_dir / f"{art}.zip", "w") as z:
            for name in release.FILES:
                z.writestr(name, f"direct-{name}")
        release.extract_local_input(in_dir, "x64", out_dir)
        for name in release.FILES:
            self.assertEqual((out_dir / name).read_text(), f"direct-{name}")

    @patch("release.api", side_effect=AssertionError("Local verification must be offline"))
    @patch("release.verify")
    def test_verify_local_download_build(self, verify, api):
        for arches in (["x64"], ["arm64"], ["x64", "arm64"]):
            with self.subTest(arches=arches):
                verify.reset_mock()
                self.check_local_build(arches, verify)
        api.assert_not_called()

    def make_local_build(self, arches):
        version = release.project_version()
        root = self.work / "-".join(arches)
        output = root / "src-tauri" / "target" / "windows-release" / f"local-{version}"
        output.mkdir(parents=True)
        for arch in arches:
            setup, portable = release.names(version, arch)
            (output / setup).write_bytes(b"test installer")
            with ZipFile(output / portable, "w") as archive:
                for name in release.FILES:
                    archive.writestr(name, "test payload")
        (output / "SHA256SUMS").write_text(release.manifest(output, version, arches))
        return root, version, output

    def check_local_build(self, arches, verify):
        root, version, output = self.make_local_build(arches)
        expected = []
        for arch in arches:
            expected.extend([release.names(version, arch)[0], "tugpgp.exe"])
        with (
            patch.object(release, "ROOT", root),
            patch.object(release, "project_version", return_value=version),
            patch.object(sys, "argv", ["release.py", "verify", "local"]),
        ):
            release.main()
            self.assertEqual([call.args[0].name for call in verify.call_args_list], expected)
            (output / expected[0]).write_bytes(b"changed")
            with self.assertRaisesRegex(SystemExit, "checksums have changed"):
                release.main()

    @patch("release.verify")
    def test_verify_one_arch_checks_entire_manifest(self, verify):
        root, version, output = self.make_local_build(["x64", "arm64"])
        with (
            patch.object(release, "ROOT", root),
            patch.object(release, "project_version", return_value=version),
            patch.object(sys, "argv", ["release.py", "verify", "local", "--arch", "x64"]),
        ):
            release.main()
            self.assertEqual(
                [call.args[0].name for call in verify.call_args_list],
                [release.names(version, "x64")[0], "tugpgp.exe"],
            )
            verify.reset_mock()
            (output / release.names(version, "arm64")[0]).write_bytes(b"changed")
            with self.assertRaisesRegex(SystemExit, "checksums have changed"):
                release.main()
            verify.assert_not_called()

    @patch("release.verify")
    def test_verify_rejects_missing_requested_arch(self, verify):
        _, version, output = self.make_local_build(["x64"])
        with self.assertRaisesRegex(SystemExit, "No Windows release files for arm64"):
            release.check(output, version, ["arm64"])
        verify.assert_not_called()

    def test_local_export_across_filesystems(self):
        version = release.project_version()
        output = self.work / "export"
        with ZipFile(self.work / f"{release.artifact_name('x64')}.zip", "w") as archive:
            for name in release.FILES:
                archive.writestr(name, "test payload")

        def build_installer(args, *, cwd, check):
            (cwd / release.names(version, "x64")[0]).write_bytes(b"test installer")

        rename = os.rename

        def cross_device_rename(src, dst):
            if Path(dst).parent == output:
                raise OSError(errno.EXDEV, "Invalid cross-device link")
            return rename(src, dst)

        with (
            patch.object(release, "ROOT", self.work),
            patch.object(release, "project_version", return_value=version),
            patch.object(sys, "argv", [
                "release.py", "build-local", str(self.work), "--skip-sign", "--output", str(output),
            ]),
            patch("release.subprocess.run", side_effect=build_installer),
            patch("os.rename", side_effect=cross_device_rename),
        ):
            release.main()
        self.assertEqual((output / "SHA256SUMS").read_text(), release.manifest(output, version, ["x64"]))

    def test_verify_local_without_release_files(self):
        with (
            patch.object(release, "ROOT", self.work),
            patch.object(release, "project_version", return_value="1.0.0"),
            patch.object(sys, "argv", ["release.py", "verify", "local", "--arch", "all"]),
            patch.object(sys, "stderr", new_callable=io.StringIO) as stderr,
            self.assertRaises(SystemExit),
        ):
            release.main()
        self.assertIn("No Windows release files found", stderr.getvalue())

    @patch("release.api")
    def test_wrong_commit_cannot_reach_download(self, api):
        api.return_value = {"conclusion": "success", "head_sha": "other"}
        with self.assertRaises(SystemExit):
            release.fetch("token", "v1.0.0", "commit", 123, "x64", self.work)
        api.assert_called_once()

    @patch("release.subprocess.run")
    def test_provenance_before_extraction(self, run):
        for arch in ("x64", "arm64"):
            sub = self.work / arch
            sub.mkdir()
            art = release.artifact_name(arch)

            def api(token, endpoint, download=None, _art=art):
                if endpoint == "actions/runs/123":
                    return dict(
                        head_sha="commit",
                        head_branch="v1.0.0",
                        conclusion="success",
                        path=release.WORKFLOW_PATH,
                    )
                if endpoint.startswith("actions/runs/123/artifacts"):
                    return {"artifacts": [dict(name=_art, id=1, expired=False)]}
                if endpoint == "actions/artifacts/1/zip":
                    data = io.BytesIO()
                    with ZipFile(data, "w") as z:
                        for name in release.FILES:
                            z.writestr(name, "bytes")
                    with ZipFile(download, "w") as z:
                        z.writestr(_art + ".zip", data.getvalue())
                    return
                self.assertTrue(endpoint.startswith("attestations/sha256:"))
                return {"attestations": [{"bundle": {}}]}

            run.side_effect = subprocess.CalledProcessError(1, "gh")
            with patch("release.api", api), self.assertRaises(subprocess.CalledProcessError):
                release.fetch("token", "v1.0.0", "commit", 123, arch, sub)
            self.assertFalse((sub / "tugpgp.exe").exists())
            command = run.call_args.args[0]
            self.assertIn("refs/tags/v1.0.0", command)
            self.assertIn("commit", command)
            self.assertIn(release.REPO + "/" + release.WORKFLOW_PATH, command)
            self.assertTrue(run.call_args.kwargs["check"])

    @patch.dict(os.environ, HARICA_SHA256="0" * 64)
    @patch("sign.subprocess.run")
    def test_valid_signature_without_timestamp_is_rejected(self, run):
        run.return_value = subprocess.CompletedProcess([], 0, "Number of verified signatures: 1\n")
        with self.assertRaisesRegex(SystemExit, "timestamp check failed"):
            sign.verify("tugpgp.exe")

    @patch("release.api")
    def test_unexpected_asset_blocks_upload(self, api):
        item = {"tag_name": "v1.0.0", "draft": True, "assets": [{"name": "unsigned.zip", "digest": "xyz"}]}
        api.return_value = [item]
        with self.assertRaisesRegex(SystemExit, "Unexpected ZIP"):
            release.upload("token", "v1.0.0", self.work, ["x64", "arm64"])
        self.assertEqual(api.call_count, 1)

    @patch("release.api")
    def test_mismatch_stops_upload(self, api):
        setup, _ = release.names("1.0.0", "x64")
        (self.work / setup).write_bytes(b"installer")
        api.side_effect = [
            [dict(id=12, tag_name="v1.0.0", draft=True, assets=[])],
            {"digest": "sha256:bad"},
        ]
        with self.assertRaisesRegex(SystemExit, "digest mismatch"):
            release.upload("token", "v1.0.0", self.work, ["x64"])


if __name__ == "__main__":
    unittest.main()

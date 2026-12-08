"""Exercise real PowerShell SelectModel, without installing or starting a model."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class LauncherFlowTests(unittest.TestCase):
    def test_select_uninstalled_then_installed_v5_then_back_to_v4(self):
        source = Path(__file__).parents[1]
        with tempfile.TemporaryDirectory(prefix="irodori-launcher-") as temp:
            root = Path(temp)
            for name in ("launcher.ps1", "model-settings.ps1", "runtime-profiles.ps1", "dependency-fixes.ps1"):
                shutil.copyfile(source / name, root / name)
            v4 = root / "server"
            (v4 / ".venv/Scripts").mkdir(parents=True)
            (v4 / ".venv/Scripts/python.exe").write_bytes(b"stub")
            (root / "installed-backend.txt").write_text("cpu")
            old_config = "IRODORI_HF_CHECKPOINT=Aratako/Irodori-TTS-v4.1-Small\nIRODORI_PORT=8090\n"
            (v4 / ".env").write_text(old_config)

            def select(choice):
                return subprocess.run(
                    ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(root / "launcher.ps1"), "-Mode", "SelectModel"],
                    input=choice + "\n", capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=30,
                )

            result = select("4")
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse((root / "active-model.txt").exists())
            self.assertEqual((v4 / ".env").read_text(), old_config)
            v5 = root / "server-v5"
            (v5 / ".venv/Scripts").mkdir(parents=True)
            (v5 / ".venv/Scripts/python.exe").write_bytes(b"stub")
            (root / "installed-backend-v5.txt").write_text("cpu")
            (v5 / "INSTALLER_SOURCE_COMMIT.txt").write_text("a469e35d8c81d5615d6af09d8e5c352f42ea4467")
            (v5 / ".env").write_text("IRODORI_HF_CHECKPOINT=old\nIRODORI_CHECKPOINT=F:/old/model.safetensors\nIRODORI_PORT=8090\n")
            result = select("5")
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual((root / "active-model.txt").read_text(), "Aratako/Irodori-TTS-v5-Small-Quantized/int8-weight-only")
            self.assertIn("IRODORI_CHECKPOINT=\n", (v5 / ".env").read_text())
            self.assertEqual((v4 / ".env").read_text(), old_config)
            self.assertEqual(len(list(v5.glob(".env.before-model-*.bak"))), 1)
            result = select("2")
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual((root / "active-model.txt").read_text(), "Aratako/Irodori-TTS-v4.1-Small")
            self.assertIn("IRODORI_PORT=8090", (v4 / ".env").read_text())
            result = select("6")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual((root / "active-model.txt").read_text(), "Aratako/Irodori-TTS-v4.1-Small")


if __name__ == "__main__":
    unittest.main()

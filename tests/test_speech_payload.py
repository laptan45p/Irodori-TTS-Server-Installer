import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("speech", Path(__file__).parents[1] / "test_speech.py")
speech = importlib.util.module_from_spec(spec)
spec.loader.exec_module(speech)


class SpeechPayloadTests(unittest.TestCase):
    def test_v4_design(self):
        payload = speech.build_payload("irodori-tts", "none", "v4")
        self.assertIn("caption", payload["irodori"])
        self.assertNotIn("voice_caption", payload["irodori"])

    def test_v5_design(self):
        payload = speech.build_payload("irodori-tts", "none", "v5")
        self.assertIn("voice_caption", payload["irodori"])
        self.assertIn("style_caption", payload["irodori"])
        self.assertNotIn("caption", payload["irodori"])

    def test_v5_registered_voice(self):
        payload = speech.build_payload("custom-model", "alice", "v5")
        self.assertEqual(payload["model"], "custom-model")
        self.assertEqual(payload["voice"], "alice")
        self.assertNotIn("voice_caption", payload["irodori"])
        self.assertNotIn("caption", payload["irodori"])

    def test_v4_registered_voice(self):
        self.assertNotIn("irodori", speech.build_payload("irodori-tts", "alice", "v4"))


if __name__ == "__main__":
    unittest.main()

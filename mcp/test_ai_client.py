"""Mocked API contract tests: no keys are read and no network calls are made."""
import io
import json
from pathlib import Path
import unittest
from unittest.mock import MagicMock, patch
from urllib.error import HTTPError, URLError

import ai_client

ROOT = Path(__file__).resolve().parent.parent
FAKE_KEY = "sk-test-local-placeholder-000"


def fixture(name):
    return json.loads((ROOT / "examples" / name).read_text(encoding="utf-8"))


def motion_plan():
    return {"name": "Wave", "duration": 1, "fps": 24, "loop": False,
            "priority": "Action", "interpolation": "cubic", "markers": [],
            "tracks": [{"joint": "Left Arm", "keys": [
                {"time": 0, "rotation": [0, 0, 0], "translation": [0, 0, 0]},
                {"time": 1, "rotation": [0, 0, 35], "translation": [0, 0, 0]}]}]}


def envelope(value):
    return {"status": "completed", "output": [{"type": "message", "content": [
        {"type": "output_text", "text": json.dumps(value)}]}],
        "usage": {"input_tokens": 10, "output_tokens": 20, "total_tokens": 30, "unsafe_extra": "omit"}}


class AIClientTests(unittest.TestCase):
    def mock_response(self, body):
        opener = MagicMock()
        opener.open.return_value.__enter__.return_value.read.return_value = json.dumps(body).encode()
        return opener

    @patch("ai_client.request.build_opener")
    def test_motion_validates_and_compiles_without_credential_in_body(self, build):
        build.return_value = self.mock_response(envelope(motion_plan()))
        result = ai_client.generate_rig_motion(fixture("rig-example.json"), "Wave", FAKE_KEY)
        self.assertEqual(result["clip"]["schema"], "rostation.animation.v2")
        self.assertEqual(len(result["clip"]["frames"]), 25)
        req = build.return_value.open.call_args.args[0]
        body = json.loads(req.data)
        self.assertEqual(req.full_url, ai_client.ENDPOINT)
        self.assertFalse(body["store"])
        self.assertTrue(body["text"]["format"]["strict"])
        self.assertNotIn(FAKE_KEY, req.data.decode())
        self.assertEqual(result["usage"], {"input_tokens": 10, "output_tokens": 20, "total_tokens": 30})
        self.assertEqual(build.return_value.open.call_count, 1)

    @patch("ai_client.request.build_opener")
    def test_director_is_rehearsed_and_unknown_export_fields_removed(self, build):
        build.return_value = self.mock_response(envelope(fixture("director-demo.json")))
        world = fixture("world-demo.json")
        world["private_extra"] = "must-not-upload"
        result = ai_client.generate_director(world, "Recovery scenario", FAKE_KEY)
        self.assertEqual(result["rehearsal"]["schema"], "rostation.director-rehearsal.v1")
        self.assertNotIn(b"must-not-upload", build.return_value.open.call_args.args[0].data)

    @patch("ai_client.request.build_opener")
    def test_invalid_export_stops_before_request(self, build):
        with self.assertRaises(ValueError):
            ai_client.generate_rig_motion({"schema": "wrong"}, "Wave", FAKE_KEY)
        build.assert_not_called()

    @patch("ai_client.request.build_opener")
    def test_invalid_model_output_is_not_returned(self, build):
        plan = motion_plan()
        plan["tracks"][0]["joint"] = "UnknownJoint"
        build.return_value = self.mock_response(envelope(plan))
        with self.assertRaisesRegex(ai_client.AIError, "local rig"):
            ai_client.generate_rig_motion(fixture("rig-example.json"), "Wave", FAKE_KEY)

    @patch("ai_client.request.build_opener")
    def test_refusal_and_incomplete_are_not_imported(self, build):
        for response, phrase in [
            ({"status": "completed", "output": [{"content": [{"type": "refusal", "refusal": "text"}]}]}, "declined"),
            ({"status": "incomplete", "output": []}, "did not finish"),
            ({"status": "completed", "output": []}, "no structured"),
        ]:
            with self.subTest(status=phrase):
                build.return_value = self.mock_response(response)
                with self.assertRaisesRegex(ai_client.AIError, phrase):
                    ai_client.generate_rig_motion(fixture("rig-example.json"), "Wave", FAKE_KEY)

    @patch("ai_client.request.build_opener")
    def test_provider_errors_are_sanitized_and_not_retried(self, build):
        for exc in [HTTPError(ai_client.ENDPOINT, 401, FAKE_KEY, {}, io.BytesIO(FAKE_KEY.encode())),
                    URLError(FAKE_KEY)]:
            with self.subTest(error=type(exc).__name__):
                opener = MagicMock()
                opener.open.side_effect = exc
                build.return_value = opener
                with self.assertRaises(ai_client.AIError) as caught:
                    ai_client.generate_rig_motion(fixture("rig-example.json"), "Wave", FAKE_KEY)
                self.assertNotIn(FAKE_KEY, str(caught.exception))
                self.assertEqual(opener.open.call_count, 1)

    def test_redirects_rejected(self):
        with self.assertRaisesRegex(ai_client.AIError, "redirect"):
            ai_client._NoRedirect().redirect_request(None, None, 302, "", {}, "https://example.com")

    @patch("ai_client.request.build_opener")
    def test_bad_key_and_model_fail_before_request(self, build):
        for key, model in [("invalid", "gpt-6.2-sol"), (FAKE_KEY, "bad\nmodel")]:
            with self.subTest(model=model), self.assertRaises(ai_client.AIError):
                ai_client.generate_rig_motion(fixture("rig-example.json"), "Wave", key, model)
        build.assert_not_called()


if __name__ == "__main__":
    unittest.main()

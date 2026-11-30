"""HTTP boundary tests. These tests never call the OpenAI API."""
import http.client
import json
import threading
import unittest
from unittest.mock import patch

from director_app import WorkspaceServer


class WorkspaceBoundaryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with patch.dict("os.environ", {"OPENAI_API_KEY": ""}):
            cls.server = WorkspaceServer(0)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=5)

    def call(self, path, payload=None, token=True, headers=None):
        conn = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=4)
        hdrs = {"Content-Type": "application/json"}
        if token:
            hdrs["X-RoStation-Token"] = self.server.token
        hdrs.update(headers or {})
        conn.request("GET" if payload is None else "POST", path,
                     None if payload is None else json.dumps(payload), hdrs)
        response = conn.getresponse()
        result = response.status, dict(response.getheaders()), response.read()
        conn.close()
        return result

    def test_page_is_local_and_no_store(self):
        status, headers, body = self.call("/")
        self.assertEqual(status, 200)
        self.assertEqual(headers["Cache-Control"], "no-store")
        self.assertIn(b"RoStation", body)
        self.assertNotIn(b"__WORKSPACE_TOKEN__", body)
        self.assertIn("frame-ancestors 'none'", headers["Content-Security-Policy"])

    def test_dns_rebinding_host_rejected(self):
        self.assertEqual(self.call("/", headers={"Host": "attacker.example"})[0], 403)

    def test_api_requires_session_token(self):
        self.assertEqual(self.call("/api/status", token=False)[0], 403)
        self.assertEqual(self.call("/api/key/clear", {}, token=False)[0], 403)

    def test_cross_origin_rejected(self):
        self.assertEqual(self.call("/api/key/clear", {}, headers={"Origin": "https://attacker.example"})[0], 403)

    def test_key_is_never_echoed_and_can_be_cleared(self):
        sample = "sk-not-a-real-key-for-local-test"
        status, _, body = self.call("/api/key", {"key": sample})
        self.assertEqual(status, 200)
        self.assertNotIn(sample.encode(), body)
        self.assertTrue(json.loads(self.call("/api/status")[2])["key_present"])
        self.assertNotIn(sample.encode(), self.call("/api/status")[2])
        self.call("/api/key/clear", {})
        self.assertFalse(json.loads(self.call("/api/status")[2])["key_present"])
        self.assertEqual(self.server.api_key, "")

    def test_invalid_key_and_media_type_rejected(self):
        self.assertEqual(self.call("/api/key", {"key": "bad"})[0], 400)
        self.assertEqual(self.call("/api/key/clear", {}, headers={"Content-Type": "text/plain"})[0], 415)

    def test_ai_action_requires_explicit_request_consent(self):
        self.assertEqual(self.call("/api/ai/director", {"world": {}, "prompt": "test"})[0], 400)

    def test_missing_key_fails_before_network(self):
        self.call("/api/key/clear", {})
        response = self.call("/api/ai/director", {"world": {}, "prompt": "test", "allow_api": True})
        self.assertEqual(response[0], 400)
        self.assertIn(b"Add your own API key", response[2])

    def test_traversal_path_not_served(self):
        self.assertEqual(self.call("/../director_app.py")[0], 404)

    def test_fixture_and_offline_rehearsal(self):
        status, _, data = self.call("/api/examples")
        self.assertEqual(status, 200)
        examples = json.loads(data)
        response = self.call("/api/director/rehearse", {"world": examples["world"], "plan": examples["plan"]})
        self.assertEqual(response[0], 200, response[2])
        result = json.loads(response[2])["result"]
        self.assertEqual(result["entry"], "blackout")
        self.assertEqual(len(result["stages"]), 4)


if __name__ == "__main__":
    unittest.main()

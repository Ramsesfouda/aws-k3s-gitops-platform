import json
import threading
import unittest
import urllib.error
import urllib.request

import main


class DemoAppTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = main.make_server(port=0)
        cls.base = f"http://127.0.0.1:{cls.server.server_address[1]}"
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()

    def get(self, path):
        with urllib.request.urlopen(self.base + path, timeout=5) as resp:
            return resp.status, resp.read().decode()

    def test_root_returns_version(self):
        status, body = self.get("/")
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["version"], main.VERSION)

    def test_probes(self):
        for path in ("/healthz", "/readyz"):
            self.assertEqual(self.get(path), (200, "ok\n"))

    def test_unknown_path_is_404(self):
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self.get("/nope")
        self.assertEqual(ctx.exception.code, 404)

    def test_metrics_count_requests(self):
        self.get("/healthz")
        _, body = self.get("/metrics")
        self.assertIn('demo_app_http_requests_total{path="/healthz",status="200"}', body)
        self.assertIn("demo_app_info", body)


if __name__ == "__main__":
    unittest.main()

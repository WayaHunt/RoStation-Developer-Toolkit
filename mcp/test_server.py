"""Tool validation regressions; skipped if optional MCP dependency is absent."""
import unittest

try:
    from server import analyze_map, generate_animation
except ModuleNotFoundError as exc:
    if exc.name != "mcp" and not str(exc.name).startswith("mcp."):
        raise
    analyze_map = generate_animation = None


RIG = {"schema": "rostation.rig.v1", "nodes": [
    {"name": "HumanoidRootPart", "parent": ""},
    {"name": "Head", "parent": "HumanoidRootPart"}]}
POSES = [{"time": 0, "rotations": {"Head": [0, 0, 0]}},
         {"time": 1, "rotations": {"Head": [0, 20, 0]}}]


@unittest.skipIf(generate_animation is None, "Optional MCP package is not installed")
class ServerValidationTests(unittest.TestCase):
    def test_v1_rejects_invalid_fps_and_loop(self):
        for kwargs in [{"fps": True}, {"fps": 1.5}, {"loop": "false"}, {"easing": []}]:
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                generate_animation(RIG, "Test", POSES, **kwargs)

    def test_v1_coalesces_near_uniform_authored_time(self):
        middle = {"time": 0.30000000001, "rotations": {"Head": [0, 10, 0]}}
        clip = generate_animation(RIG, "Test", [POSES[0], middle, POSES[1]], fps=10)
        times = [frame["time"] for frame in clip["frames"]]
        self.assertIn(middle["time"], times)
        self.assertNotIn(0.3, times)
        self.assertTrue(all(b-a >= 0.000001 for a, b in zip(times, times[1:])))

    def test_v1_malformed_pose_has_actionable_validation(self):
        for poses in [None, [POSES[0], None], [POSES[0], {"time": 1}],
                      [POSES[0], {"time": 1, "rotations": []}]]:
            with self.subTest(poses=poses), self.assertRaises(ValueError):
                generate_animation(RIG, "Test", poses)

    def test_v1_hold_semantics_preserved(self):
        clip = generate_animation(RIG, "Test", [POSES[0], POSES[1], {"time": 2, "rotations": {}}], fps=1)
        self.assertEqual(clip["frames"][-1]["rotations"]["Head"], [0, 20, 0])
        self.assertEqual(clip["schema"], "rostation.animation.v1")

    def test_map_rejects_invalid_counts_and_examples(self):
        counts = dict.fromkeys(["parts", "meshParts", "uniqueMeshReferences", "unanchored",
                               "shadowParts", "lights", "emitters", "particleRate"], 0)
        for update in [{"counts": None}, {"counts": dict(counts, parts=True)},
                       {"counts": dict(counts, parts=0.5)}, {"examples": []},
                       {"meshes": [{}]}, {"meshListTruncated": "false"}]:
            snapshot = dict({"schema": "rostation.map.v1", "counts": counts}, **update)
            with self.subTest(update=update), self.assertRaises(ValueError):
                analyze_map(snapshot)


if __name__ == "__main__":
    unittest.main()

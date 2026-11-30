import unittest
from motion import build_clip, number, rig_names, sample_times


def keys(a=0,b=40,c=80):
    return [{"time":0,"rotation":[a,0,0]},
            {"time":0.3,"rotation":[b,0,0]},
            {"time":1,"rotation":[c,0,0]}]


class MotionTests(unittest.TestCase):
    def test_independent_timing_and_markers(self):
        out=build_clip({"Arm","Chest"},"Test",1,{
            "Arm":keys(),
            "Chest":[{"time":0,"rotation":[0,0,0]},
                     {"time":0.45,"rotation":[10,0,0],"translation":[0,0.2,0]},
                     {"time":1,"rotation":[0,0,0],"translation":[0,0,0]}]
        },[{"time":0.41,"name":"VisualImpact","value":"fx"}],fps=24)
        frames={f["time"]:f for f in out["frames"]}
        self.assertEqual(frames[0.3]["rotations"]["Arm"],[40,0,0])
        self.assertEqual(frames[0.45]["translations"]["Chest"],[0,0.2,0])
        self.assertEqual(frames[0.41]["markers"][0]["name"],"VisualImpact")
        self.assertNotIn("Chest",frames[1]["translations"] if "translations" in frames[1] else {})
        self.assertTrue(all(0<=f["rotations"]["Arm"][0]<=80 for f in out["frames"]))
        self.assertEqual(out["schema"],"rostation.animation.v2")

    def test_linear(self):
        out=build_clip({"Arm"},"Test",1,{"Arm":keys(0,30,100)},fps=10,interpolation="linear")
        frames={f["time"]:f for f in out["frames"]}
        self.assertAlmostEqual(frames[0.5]["rotations"]["Arm"][0],50)

    def test_loop_and_priority(self):
        out=build_clip({"Arm"},"Idle",1,{"Arm":keys(0,30,0)},loop=True,priority="Idle")
        self.assertEqual(out["frames"][0]["rotations"],out["frames"][-1]["rotations"])
        self.assertEqual(out["priority"],"Idle")
        with self.assertRaises(ValueError):
            build_clip({"Arm"},"Bad",1,{"Arm":keys()},loop=True)

    def test_invalid_inputs(self):
        for tracks in ({"Other":keys()}, {"Arm":keys(-170,170,0)}, {"Arm":keys(0,181,0)}):
            with self.subTest(tracks=tracks),self.assertRaises(ValueError):
                build_clip({"Arm"},"Bad",1,tracks)
        with self.assertRaises(ValueError):
            build_clip({"Arm"},"Bad",1,{"Arm":keys()},markers=[{"time":2,"name":"Event"}])
        with self.assertRaises(ValueError):
            build_clip({"Arm"},"Bad",30,{"Arm":keys()},fps=60)

    def test_near_uniform_time(self):
        out=build_clip({"Arm"},"Test",1,{"Arm":[{"time":0,"rotation":[0,0,0]},
            {"time":0.30000000001,"rotation":[10,0,0]},
            {"time":1,"rotation":[0,0,0]}]},fps=10)
        self.assertTrue(all(b["time"]-a["time"]>=0.000001 for a,b in zip(out["frames"],out["frames"][1:])))

    def test_malformed_keys_and_markers_are_validation_errors(self):
        for bad in [None, {}, {"time": "bad"}, []]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                build_clip({"Arm"}, "Test", 1, {"Arm": [bad, {"time": 1}]})
        for bad in [None, {}, {"time": 0}, []]:
            with self.subTest(marker=bad), self.assertRaises(ValueError):
                build_clip({"Arm"}, "Test", 1, {"Arm": keys()}, markers=[bad])

    def test_nonfinite_and_huge_numbers_rejected(self):
        for bad in [True, float("nan"), float("inf"), 10**1000]:
            with self.subTest(kind=type(bad).__name__), self.assertRaises(ValueError):
                number(bad)

    def test_frame_cap_includes_both_endpoints(self):
        self.assertEqual(len(sample_times([0, 239/30], 239/30, 30)), 240)
        with self.assertRaises(ValueError):
            sample_times([0, 8], 8, 30)

    def test_rig_rejects_duplicate_or_disconnected_nodes(self):
        root = {"name": "HumanoidRootPart", "parent": ""}
        for node in [{"name": "HumanoidRootPart", "parent": "HumanoidRootPart"},
                     {"name": "Arm", "parent": "Missing"}, None]:
            with self.subTest(node=node), self.assertRaises(ValueError):
                rig_names({"schema": "rostation.rig.v1", "nodes": [root, node]})

    def test_bad_enum_types_and_loop_rejected(self):
        for kwargs in [{"loop": 1}, {"fps": True}, {"priority": []}, {"interpolation": []}]:
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                build_clip({"Arm"}, "Test", 1, {"Arm": keys()}, **kwargs)


if __name__=="__main__":
    unittest.main()

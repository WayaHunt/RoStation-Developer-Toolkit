import copy
import json
from pathlib import Path
import unittest

from scenario import simulate_scenario, rank_single_failures, suggest_recovery, validate_world
from director import rehearse_director, validate_director

ROOT = Path(__file__).resolve().parents[1]


def system(ident, provides=(), requires=(), enabled=True):
    return {"id": ident, "provides": list(provides), "requires": list(requires), "enabled": enabled}


def world(*systems):
    return {"schema": "rostation.world.v1", "systems": list(systems)}


class ScenarioTests(unittest.TestCase):
    def setUp(self):
        self.world = json.loads((ROOT / "examples/world-demo.json").read_text())

    def test_redundant_provider_prevents_cascade(self):
        result = simulate_scenario(self.world, ["grid"])
        self.assertEqual(result["newly_impacted_system_ids"], [])
        self.assertIn("hospital", result["active_system_ids"])
        self.assertEqual(result["lost_capabilities"], [])

    def test_multiple_failure_cascade_and_provider_explanation(self):
        result = simulate_scenario(self.world, ["grid", "backup"])
        self.assertEqual(result["newly_impacted_system_ids"], ["dispatch", "garage", "hospital"])
        self.assertEqual(result["affected_system_ids"], ["backup", "dispatch", "garage", "grid", "hospital"])
        self.assertEqual(result["lost_capabilities"], ["healing", "power", "response", "vehicles"])
        state = next(x for x in result["system_states"] if x["id"] == "hospital")
        self.assertEqual(state["missing_capabilities"][0]["provider_ids"], ["backup", "grid"])
        self.assertEqual(state["status"], "cascade_blocked")

    def test_and_requirements(self):
        sample = world(system("a", ["a"]), system("b", ["b"]), system("consumer", ["c"], ["a", "b"]))
        self.assertNotIn("consumer", simulate_scenario(sample, ["a"])["active_system_ids"])

    def test_unseeded_cycle_does_not_activate(self):
        sample = world(system("a", ["a"], ["b"]), system("b", ["b"], ["a"]))
        result = simulate_scenario(sample)
        self.assertEqual(result["active_system_ids"], [])
        self.assertEqual(result["preexisting_blocked_system_ids"], ["a", "b"])
        self.assertEqual(result["system_states"][0]["cause_path"][0]["reason"], "ungrounded_dependency_cycle")

    def test_cycle_with_external_provider_activates(self):
        sample = world(system("a", ["a"], ["b"]), system("b", ["b"], ["a"]), system("seed", ["a"]))
        self.assertEqual(len(simulate_scenario(sample)["active_system_ids"]), 3)
        self.assertEqual(simulate_scenario(sample, ["seed"])["newly_impacted_system_ids"], ["a", "b"])

    def test_preexisting_blockage_is_not_counted_as_new(self):
        sample = world(system("source", ["a"]), system("already_missing", ["b"], ["unknown"]), system("off", ["c"], enabled=False))
        result = simulate_scenario(sample, ["source"])
        self.assertEqual(result["preexisting_blocked_system_ids"], ["already_missing", "off"])
        self.assertEqual(result["newly_impacted_system_ids"], [])

    def test_missing_provider_has_specific_reason(self):
        result = simulate_scenario(world(system("consumer", [], ["missing"])))
        self.assertEqual(result["system_states"][0]["cause_path"][-1]["reason"], "no_declared_provider")

    def test_order_independence_and_no_mutation(self):
        original = copy.deepcopy(self.world)
        reversed_world = copy.deepcopy(self.world)
        reversed_world["systems"].reverse()
        self.assertEqual(simulate_scenario(self.world, ["grid", "fuel"]), simulate_scenario(reversed_world, ["fuel", "grid"]))
        self.assertEqual(self.world, original)

    def test_recovery_compares_each_restoration(self):
        result = suggest_recovery(self.world, ["grid", "backup"])
        self.assertEqual(len(result["options"]), 2)
        self.assertEqual([x["restored_count"] for x in result["options"]], [4, 4])
        self.assertEqual(suggest_recovery(self.world, [])["options"], [])

    def test_baseline_disabled_system_is_not_magically_restored(self):
        result = suggest_recovery(world(system("off", ["power"], enabled=False)), ["off"])
        self.assertEqual(result["options"][0]["restored_count"], 0)

    def test_failure_ranking_uses_cascade_count(self):
        result = rank_single_failures(self.world)
        self.assertEqual(result["rankings"][0]["system_id"], "garage")
        self.assertEqual(result["rankings"][0]["newly_impacted_system_ids"], ["dispatch"])
        fuel = next(x for x in result["rankings"] if x["system_id"] == "fuel")
        self.assertEqual(fuel["newly_impacted_system_ids"], ["backup"])

    def test_maximum_world_long_chain(self):
        sample = world(*[system(f"s{i}", [f"c{i}"], [] if i == 0 else [f"c{i-1}"]) for i in range(256)])
        result = simulate_scenario(sample, ["s0"])
        self.assertEqual(len(result["newly_impacted_system_ids"]), 255)
        self.assertTrue(all(len(x["cause_path"]) <= 33 for x in result["system_states"]))

    def test_dense_provider_details_are_bounded_but_complete_globally(self):
        providers = [system(f"s{i}", ["power"], enabled=False) for i in range(32)]
        result = simulate_scenario(world(*providers, system("consumer", [], ["power"])))
        state = next(x for x in result["system_states"] if x["id"] == "consumer")
        missing = state["missing_capabilities"][0]
        self.assertEqual(missing["provider_count"], 32)
        self.assertEqual(len(missing["provider_ids"]), 16)
        self.assertTrue(missing["providers_truncated"])
        self.assertEqual(len(result["capability_providers"]["power"]), 32)

    def test_invalid_worlds(self):
        bad = [None, {}, world(), world(system("a"), system("a")),
               world(system("a", ["Uppercase"])), world(system("a", ["a", "a"])),
               world(system("a", enabled=1)), world(system("한" * 27)),
               world(*[system(str(i)) for i in range(257)])]
        for value in bad:
            with self.subTest(value=str(value)[:80]), self.assertRaises(ValueError):
                validate_world(value)

    def test_unknown_or_malformed_disabled_rejected(self):
        for value in (["unknown"], ["grid", "grid"], "grid", [1], {}):
            with self.subTest(value=value), self.assertRaises(ValueError):
                simulate_scenario(self.world, value)


class DirectorTests(unittest.TestCase):
    def setUp(self):
        self.world = json.loads((ROOT / "examples/world-demo.json").read_text())
        self.plan = json.loads((ROOT / "examples/director-demo.json").read_text())

    def test_demo_rehearses_all_branches(self):
        result = rehearse_director(self.world, self.plan)
        self.assertEqual(result["terminal_stage_ids"], ["complete"])
        by_id = {x["id"]: x for x in result["stages"]}
        self.assertEqual(len(by_id["blackout"]["simulation"]["newly_impacted_system_ids"]), 3)
        self.assertEqual(by_id["complete"]["simulation"]["unavailable_system_ids"], [])

    def test_stage_failure_lists_are_whole_state_not_delta(self):
        result = rehearse_director(self.world, self.plan)
        by_id = {x["id"]: x for x in result["stages"]}
        self.assertIn("grid", by_id["grid_restored"]["simulation"]["active_system_ids"])
        self.assertNotIn("grid", by_id["backup_restored"]["simulation"]["active_system_ids"])

    def test_hallucinated_system_is_rejected(self):
        self.plan["stages"][0]["disabled_system_ids"] = ["invented"]
        with self.assertRaises(ValueError):
            validate_director(self.world, self.plan)

    def test_cycle_is_rejected(self):
        self.plan["stages"][-1]["choices"] = [{"label": "loop", "next_stage_id": "blackout"}]
        with self.assertRaises(ValueError):
            validate_director(self.world, self.plan)

    def test_unreachable_branch_is_rejected(self):
        self.plan["stages"][0]["choices"].pop()
        with self.assertRaises(ValueError):
            validate_director(self.world, self.plan)

    def test_missing_choice_destination_is_rejected(self):
        self.plan["stages"][0]["choices"][0]["next_stage_id"] = "missing"
        with self.assertRaises(ValueError):
            validate_director(self.world, self.plan)

    def test_plan_validation_does_not_mutate_input(self):
        original = copy.deepcopy(self.plan)
        validate_director(self.world, self.plan)
        self.assertEqual(self.plan, original)

    def test_duplicate_stage_and_choice_rejected(self):
        for kind in ("stage", "choice"):
            plan = copy.deepcopy(self.plan)
            if kind == "stage":
                plan["stages"][1]["id"] = plan["stages"][0]["id"]
            else:
                plan["stages"][0]["choices"].append(copy.deepcopy(plan["stages"][0]["choices"][0]))
            with self.subTest(kind=kind), self.assertRaises(ValueError):
                validate_director(self.world, plan)


if __name__ == "__main__":
    unittest.main()

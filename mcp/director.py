"""Validate and rehearse bounded branching story plans against a declared world."""
import re
from scenario import validate_world, simulate_scenario, suggest_recovery, _text

STAGE_ID = re.compile(r"[a-z][a-z0-9_-]{0,47}\Z")


def _stage_id(value):
    if not isinstance(value, str) or not STAGE_ID.fullmatch(value):
        raise ValueError("Stage ids use lowercase letters, numbers, underscores and hyphens; start with a letter")
    return value


def validate_director(world, plan):
    """Return a detached normalized plan; reject invented systems and unreachable branches."""
    normalized_world = validate_world(world)
    known = {item["id"] for item in normalized_world["systems"]}
    if not isinstance(plan, dict) or plan.get("schema") != "rostation.director.v1":
        raise ValueError("Expected rostation.director.v1")
    stages = plan.get("stages")
    if not isinstance(stages, list) or not 2 <= len(stages) <= 8:
        raise ValueError("Director plan requires 2-8 stages")
    result = {"schema": "rostation.director.v1",
              "title": _text(plan.get("title"), "Plan title", 120),
              "premise": _text(plan.get("premise"), "Plan premise", 2400),
              "entry": _stage_id(plan.get("entry")), "stages": []}
    seen = set()
    for item in stages:
        if not isinstance(item, dict):
            raise ValueError("Each stage must be an object")
        ident = _stage_id(item.get("id"))
        if ident in seen:
            raise ValueError("Duplicate stage id: " + ident)
        seen.add(ident)
        disabled = item.get("disabled_system_ids")
        if not isinstance(disabled, list) or len(disabled) > 256:
            raise ValueError("Each stage needs a whole-state disabled_system_ids list")
        if any(not isinstance(x, str) or x not in known for x in disabled):
            raise ValueError("Director plan references an unknown system")
        if len(set(disabled)) != len(disabled):
            raise ValueError("Duplicate disabled system id")
        objectives = item.get("objectives")
        if not isinstance(objectives, list) or not 1 <= len(objectives) <= 4:
            raise ValueError("Each stage needs 1-4 objectives")
        objectives = [_text(x, "Objective", 400) for x in objectives]
        choices = item.get("choices")
        if not isinstance(choices, list) or len(choices) > 3:
            raise ValueError("Each stage permits 0-3 choices")
        normalized_choices, targets = [], set()
        for choice in choices:
            if not isinstance(choice, dict):
                raise ValueError("Choice must be an object")
            target = _stage_id(choice.get("next_stage_id"))
            if target in targets:
                raise ValueError("Duplicate choice destination")
            targets.add(target)
            normalized_choices.append({"label": _text(choice.get("label"), "Choice label", 160),
                                       "next_stage_id": target})
        result["stages"].append({"id": ident,
                                  "title": _text(item.get("title"), "Stage title", 120),
                                  "narration": _text(item.get("narration"), "Stage narration", 4000),
                                  "disabled_system_ids": sorted(disabled),
                                  "objectives": objectives, "choices": normalized_choices})
    if result["entry"] not in seen:
        raise ValueError("Entry stage does not exist")
    by_id = {x["id"]: x for x in result["stages"]}
    for item in result["stages"]:
        if any(choice["next_stage_id"] not in by_id for choice in item["choices"]):
            raise ValueError("Choice destination does not exist")
    visited, visiting = set(), set()

    def visit(ident):
        if ident in visiting:
            raise ValueError("Director plan must be acyclic")
        if ident in visited:
            return
        visiting.add(ident)
        for choice in by_id[ident]["choices"]:
            visit(choice["next_stage_id"])
        visiting.remove(ident)
        visited.add(ident)

    visit(result["entry"])
    if visited != seen:
        raise ValueError("All stages must be reachable from entry")
    if not any(not x["choices"] for x in result["stages"]):
        raise ValueError("At least one stage must be terminal")
    return result


def rehearse_director(world, plan):
    """Simulate each stage's complete failure state; choices remain authored narrative."""
    normalized_world = validate_world(world)
    normalized = validate_director(normalized_world, plan)
    stages = []
    for item in normalized["stages"]:
        stages.append({**item,
                       "simulation": simulate_scenario(normalized_world, item["disabled_system_ids"]),
                       "recovery": suggest_recovery(normalized_world, item["disabled_system_ids"])})
    return {"schema": "rostation.director-rehearsal.v1", "plan": normalized,
            "entry": normalized["entry"],
            "terminal_stage_ids": [item["id"] for item in normalized["stages"] if not item["choices"]],
            "stages": stages,
            "limitations": "Rehearses declared capability availability. Narrative, objectives and choices are proposals; no gameplay, quests or live events are installed or executed."}

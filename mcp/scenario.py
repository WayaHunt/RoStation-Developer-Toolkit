"""Deterministic rehearsal of explicitly declared gameplay capabilities.

This module never inspects or changes a live Roblox place. A capability has
alternative providers (OR); a system needs every declared requirement (AND).
Availability is the least fixed point, so dependency cycles cannot power
themselves without an available external provider.
"""
from collections import deque
import re

CAPABILITY = re.compile(r"[a-z][a-z0-9_.:-]{0,63}\Z")
LIMITATIONS = (
    "A model of declared capabilities only; it does not execute scripts, measure "
    "runtime behavior, infer undeclared dependencies, or edit the live game."
)


def _text(value, field, maximum, allow_empty=False):
    if not isinstance(value, str):
        raise ValueError(f"{field} must be text")
    if not (0 if allow_empty else 1) <= len(value.encode("utf-8")) <= maximum:
        raise ValueError(f"{field} exceeds its UTF-8 byte limit")
    if "\x00" in value:
        raise ValueError(f"{field} cannot contain a null character")
    return value


def _capabilities(value, field):
    if not isinstance(value, list) or len(value) > 32:
        raise ValueError(f"{field} must be a list of at most 32 capabilities")
    if any(not isinstance(item, str) or not CAPABILITY.fullmatch(item) for item in value):
        raise ValueError(f"{field} has an invalid capability name")
    if len(set(value)) != len(value):
        raise ValueError(f"{field} contains duplicate capabilities")
    return sorted(value)


def validate_world(snapshot):
    """Validate and return a detached, normalized rostation.world.v1 object."""
    if not isinstance(snapshot, dict) or snapshot.get("schema") != "rostation.world.v1":
        raise ValueError("Expected rostation.world.v1")
    systems = snapshot.get("systems")
    if not isinstance(systems, list) or not 1 <= len(systems) <= 256:
        raise ValueError("World must contain 1-256 declared systems")
    result, seen = [], set()
    for item in systems:
        if not isinstance(item, dict):
            raise ValueError("Each system must be an object")
        ident = _text(item.get("id"), "System id", 80)
        if ident in seen:
            raise ValueError("Duplicate system id: " + ident)
        seen.add(ident)
        enabled = item.get("enabled", True)
        if not isinstance(enabled, bool):
            raise ValueError("System enabled must be a boolean")
        result.append({
            "id": ident,
            "name": _text(item.get("name", ident), "System name", 256),
            "path": _text(item.get("path", ""), "System path", 1024, True),
            "enabled": enabled,
            "provides": _capabilities(item.get("provides", []), "provides"),
            "requires": _capabilities(item.get("requires", []), "requires"),
        })
    return {"schema": "rostation.world.v1", "systems": sorted(result, key=lambda x: x["id"])}


def _disabled_ids(disabled, by_id):
    if disabled is None:
        return set()
    if not isinstance(disabled, list) or len(disabled) > 256:
        raise ValueError("disabled must be a list of at most 256 system ids")
    if any(not isinstance(value, str) or value not in by_id for value in disabled):
        raise ValueError("Every disabled id must identify a declared system")
    if len(set(disabled)) != len(disabled):
        raise ValueError("Disabled ids must be unique")
    return set(disabled)


def _evaluate(systems, disabled):
    active, capabilities = set(), set()
    by_id = {item["id"]: item for item in systems}
    waiting, remaining, queue = {}, {}, deque()
    for item in systems:
        ident = item["id"]
        if ident in disabled or not item["enabled"]:
            continue
        remaining[ident] = len(item["requires"])
        if not remaining[ident]:
            queue.append(ident)
        for cap in item["requires"]:
            waiting.setdefault(cap, []).append(ident)
    # Each capability becomes available once. Each requirement edge is visited
    # once; ranking all 256 failures remains bounded even for reverse chains.
    while queue:
        ident = queue.popleft()
        active.add(ident)
        for cap in by_id[ident]["provides"]:
            if cap in capabilities:
                continue
            capabilities.add(cap)
            for consumer in waiting.get(cap, []):
                remaining[consumer] -= 1
                if remaining[consumer] == 0:
                    queue.append(consumer)
    return active, capabilities


def _providers(systems):
    result = {}
    for item in systems:
        for cap in item["provides"]:
            result.setdefault(cap, []).append(item["id"])
    return result


def _blocking_path(start, by_id, providers, active, capabilities, disabled):
    """One bounded illustrative obstruction path, not a proof of every OR branch."""
    queue, seen = deque([(start, [])]), {start}
    examined = 0
    while queue:
        ident, path = queue.popleft()
        if len(path) >= 32:
            return path + [{"system_id": ident, "reason": "dependency_trace_limit", "note": "Trace limited to 32 links; availability calculation remains exact."}]
        item = by_id[ident]
        if ident in disabled:
            return path + [{"system_id": ident, "reason": "scenario_disabled"}]
        if not item["enabled"]:
            return path + [{"system_id": ident, "reason": "baseline_disabled"}]
        for cap in item["requires"]:
            if cap in capabilities:
                continue
            next_path = path + [{"system_id": ident, "missing_capability": cap}]
            candidates = providers.get(cap, [])
            if not candidates:
                return next_path + [{"capability": cap, "reason": "no_declared_provider"}]
            for provider in candidates:
                examined += 1
                if examined > 2048:
                    return [{"system_id": start, "reason": "dependency_trace_limit", "note": "See capability_providers for all alternatives in this dense graph."}]
                if provider not in active and provider not in seen:
                    seen.add(provider)
                    queue.append((provider, next_path))
    return [{"system_id": start, "reason": "ungrounded_dependency_cycle"}]


def _simulate(world, disabled):
    systems = world["systems"]
    by_id = {item["id"]: item for item in systems}
    providers = _providers(systems)
    baseline_active, baseline_caps = _evaluate(systems, set())
    active, capabilities = _evaluate(systems, disabled)
    all_ids = set(by_id)
    affected = baseline_active - active
    preexisting = all_ids - baseline_active
    states = []
    for item in systems:
        ident = item["id"]
        if ident in active:
            status = "active"
        elif ident in disabled:
            status = "disabled"
        elif ident in preexisting:
            status = "preexisting_blocked"
        else:
            status = "cascade_blocked"
        missing = []
        for cap in item["requires"]:
            if cap not in capabilities:
                candidate_ids = providers.get(cap, [])
                disabled_providers = [p for p in candidate_ids if p in disabled]
                blocked_providers = [p for p in candidate_ids if p not in active and p not in disabled]
                missing.append({"capability": cap, "provider_ids": candidate_ids[:16],
                                "provider_count": len(candidate_ids), "providers_truncated": len(candidate_ids) > 16,
                                "disabled_provider_ids": disabled_providers[:16],
                                "disabled_provider_count": len(disabled_providers),
                                "blocked_provider_ids": blocked_providers[:16],
                                "blocked_provider_count": len(blocked_providers)})
        states.append({"id": ident, "name": item["name"], "path": item["path"],
                       "status": status, "missing_capabilities": missing,
                       "cause_path": [] if ident in active else _blocking_path(ident, by_id, providers, active, capabilities, disabled)})
    return {
        "schema": "rostation.scenario.v1",
        "disabled_system_ids": sorted(disabled),
        "active_system_ids": sorted(active),
        "unavailable_system_ids": sorted(all_ids - active),
        "affected_system_ids": sorted(affected),
        "newly_impacted_system_ids": sorted(affected - disabled),
        "preexisting_blocked_system_ids": sorted(preexisting),
        "available_capabilities": sorted(capabilities),
        "lost_capabilities": sorted(baseline_caps - capabilities),
        "system_states": states,
        "capability_providers": providers,
        "baseline": {"active_system_ids": sorted(baseline_active),
                     "unavailable_system_ids": sorted(preexisting),
                     "available_capabilities": sorted(baseline_caps)},
        "cause_path_note": "One illustrative obstruction path per unavailable system, at most 32 links. Per-system provider lists sample up to 16 ids; capability_providers contains all declared alternatives. A path alone does not prove all alternative failures.",
        "limitations": LIMITATIONS,
    }


def simulate_scenario(snapshot, disabled=None):
    """Compare hypothetical failures with the same world's baseline."""
    world = validate_world(snapshot)
    by_id = {item["id"]: item for item in world["systems"]}
    return _simulate(world, _disabled_ids(disabled, by_id))


def rank_single_failures(snapshot):
    """Rank each enabled baseline-active system by cascade size, then lost capabilities."""
    world = validate_world(snapshot)
    baseline_active, baseline_caps = _evaluate(world["systems"], set())
    rows = []
    for ident in sorted(baseline_active):
        active, caps = _evaluate(world["systems"], {ident})
        affected = baseline_active - active
        downstream = affected - {ident}
        rows.append({"system_id": ident, "affected_system_ids": sorted(affected),
                     "newly_impacted_system_ids": sorted(downstream),
                     "downstream_count": len(downstream), "affected_count": len(affected),
                     "lost_capabilities": sorted(baseline_caps - caps)})
    rows.sort(key=lambda row: (-row["downstream_count"], -len(row["lost_capabilities"]), row["system_id"]))
    return {"schema": "rostation.failure-ranking.v1", "rankings": rows,
            "excluded_preexisting_blocked_system_ids": sorted({x["id"] for x in world["systems"]} - baseline_active),
            "ranking_basis": "Cascade count, then number of lost declared capabilities; not runtime risk or failure probability.",
            "limitations": LIMITATIONS}


def suggest_recovery(snapshot, disabled):
    """Compare restoring each one disabled system. Multi-step recovery is not optimized."""
    world = validate_world(snapshot)
    by_id = {item["id"]: item for item in world["systems"]}
    failed = _disabled_ids(disabled, by_id)
    active, caps = _evaluate(world["systems"], failed)
    rows = []
    for ident in sorted(failed):
        restored_active, restored_caps = _evaluate(world["systems"], failed - {ident})
        recovered = restored_active - active
        rows.append({"system_id": ident, "restored_system_ids": sorted(recovered),
                     "restored_count": len(recovered),
                     "restored_capabilities": sorted(restored_caps - caps),
                     "remaining_disabled_system_ids": sorted(failed - {ident}),
                     "baseline_enabled": by_id[ident]["enabled"]})
    rows.sort(key=lambda row: (-row["restored_count"], -len(row["restored_capabilities"]), row["system_id"]))
    return {"schema": "rostation.recovery.v1", "disabled_system_ids": sorted(failed),
            "options": rows,
            "scope": "Independent one-system restoration candidates, not an optimal multi-step recovery plan.",
            "limitations": LIMITATIONS}

"""Local stdio MCP tools. No Studio connection or network access is required."""
from typing import Any
from mcp.server.fastmcp import FastMCP
from motion import build_clip, number, rig_names, sample_times, text_field, vector

mcp = FastMCP("rostation-toolkit")


def _number(value: Any) -> float:
    return number(value)


@mcp.tool()
def analyze_map(snapshot: dict[str, Any]) -> dict[str, Any]:
    """Review a rostation.map.v1 export; return review candidates, not automatic edits."""
    if not isinstance(snapshot, dict) or snapshot.get("schema") != "rostation.map.v1":
        raise ValueError("Use Export map audit JSON in Studio")
    source_counts = snapshot.get("counts")
    if not isinstance(source_counts, dict):
        raise ValueError("Expected map counts")
    counts = {key: source_counts[key] for key in (
        "instances", "parts", "meshParts", "specialMeshes", "uniqueMeshReferences",
        "unanchored", "collidable", "shadowParts", "lights", "emitters", "particleRate", "animations"
    ) if key in source_counts}
    for key in ("parts", "meshParts", "uniqueMeshReferences", "unanchored", "shadowParts", "lights", "emitters", "particleRate"):
        if key not in counts or _number(counts[key]) < 0:
            raise ValueError("Missing or negative count: " + key)
        if key != "particleRate" and counts[key] != int(counts[key]):
            raise ValueError("Expected an integer count: " + key)
    for key, value in counts.items():
        if _number(value) < 0 or (key != "particleRate" and value != int(value)):
            raise ValueError("Invalid map count: " + key)
    examples = snapshot.get("examples", {})
    if not isinstance(examples, dict):
        raise ValueError("Expected map example lists")
    for paths in examples.values():
        if not isinstance(paths, list) or len(paths) > 10 or any(not isinstance(p, str) or len(p) > 4096 for p in paths):
            raise ValueError("Expected at most 10 example paths per category")
    meshes = snapshot.get("meshes", [])
    if not isinstance(meshes, list) or len(meshes) > 100:
        raise ValueError("Expected at most 100 mesh references")
    for mesh in meshes:
        if (not isinstance(mesh, dict) or not isinstance(mesh.get("id"), str)
                or len(mesh["id"]) > 2048 or "count" not in mesh
                or _number(mesh["count"]) < 0 or mesh["count"] != int(mesh["count"])):
            raise ValueError("Invalid mesh reference")
    if not isinstance(snapshot.get("meshListTruncated", False), bool):
        raise ValueError("Invalid mesh truncation flag")
    reviews = []
    for key, reason, action in (
        ("unanchored", "Potential physics cost", "Identify genuinely static decoration; keep moving assemblies, characters and physics mechanisms unchanged."),
        ("shadowParts", "Potential rendering cost", "Test CastShadow=false on small nonessential decorations; compare visual quality and frame time."),
        ("lights", "Potential lighting cost", "Review overlapping local lights and shadow settings; preserve navigation and mood."),
        ("emitters", "Potential particle cost", "Review Rate, Lifetime and overlapping effects; test particle budgets on target hardware."),
    ):
        if counts[key] > 0:
            reviews.append({"category": key, "count": counts[key], "reason": reason,
                            "action": action, "examples": examples.get(key, [])})
    return {"schema": "rostation.map-review.v1", "counts": counts,
            "review_candidates": reviews,
            "mesh_reference_sample": snapshot.get("meshes", []) or [],
            "mesh_list_truncated": snapshot.get("meshListTruncated", False),
            "mesh_advice": "Repeated mesh IDs may be useful reuse. Review actual geometry, materials, fidelity and collision complexity; do not merge/delete based on IDs alone.",
            "validation": ["Measure baseline and after on the same device and scene.",
                           "Compare frame time, physics, rendering and memory in Studio.",
                           "Apply one approved, reversible batch at a time.",
                           "Retest gameplay, collision, navigation and visual quality."],
            "limitations": "Inventory only. No live edits or triangle/FPS/memory measurements."}


def _rig_names(rig: dict[str, Any]) -> set[str]:
    return rig_names(rig)


@mcp.tool()
def generate_animation(rig: dict[str, Any], name: str, key_poses: list[dict[str, Any]],
                       fps: int = 24, loop: bool = False,
                       easing: str = "smoothstep") -> dict[str, Any]:
    """Resample AI-authored joint key poses into importable Studio animation JSON.
    Each pose: {"time": seconds, "rotations": {"PartName": [x,y,z] degrees}}.
    Omitted joints hold their previous rotation (initially identity).
    Easing: smoothstep for intentional holds, linear for continuous timing.
    """
    allowed = _rig_names(rig)
    text_field(name, 1, 80)
    if (isinstance(fps, bool) or not isinstance(fps, int) or not 1 <= fps <= 60
            or not isinstance(easing, str) or easing not in {"smoothstep", "linear"}
            or not isinstance(loop, bool)):
        raise ValueError("Invalid sample rate or easing")
    if not isinstance(key_poses, list) or not 2 <= len(key_poses) <= 240:
        raise ValueError("Provide 2-240 key poses")
    times, states = [], []
    state = {}
    for item in key_poses:
        if not isinstance(item, dict) or "time" not in item or not isinstance(item.get("rotations"), dict):
            raise ValueError("Every pose needs time and a rotations object")
        t = _number(item["time"])
        if not 0 <= t <= 30 or (times and t-times[-1] < 0.000001) or (not times and t != 0):
            raise ValueError("Start at zero with strictly increasing times, maximum 30 s")
        for joint, angles in item["rotations"].items():
            if joint not in allowed:
                raise ValueError("Unknown joint in pose")
            state[joint] = vector(angles, 180)
        times.append(t)
        states.append(dict(state))
    active = sorted(state)
    if not active:
        raise ValueError("At least one joint must be animated")
    if loop and any(states[0].get(j, [0,0,0]) != states[-1].get(j, [0,0,0]) for j in active):
        raise ValueError("For a seamless loop, first and final rotations must match")
    duration = times[-1]
    # Preserve authored key times, adding uniform samples within each interval.
    # Bound the output before building the frame list.
    samples = sample_times(times, duration, fps)
    frames = []
    segment = 0
    for t in samples:
        while segment < len(times)-2 and t > times[segment+1]:
            segment += 1
        u = (t-times[segment])/(times[segment+1]-times[segment])
        w = u*u*(3-2*u) if easing == "smoothstep" else u
        rotations = {}
        for j in active:
            a = states[segment].get(j,[0,0,0])
            b = states[segment+1].get(j,[0,0,0])
            rotations[j] = [round(x+(y-x)*w,5) for x,y in zip(a,b)]
        frames.append({"time": t, "rotations": rotations})
    return {"schema": "rostation.animation.v1", "name": name, "loop": loop, "frames": frames}


@mcp.tool()
def generate_motion(rig: dict[str, Any], name: str, duration: float,
                    tracks: dict[str, list[dict[str, Any]]],
                    markers: list[dict[str, Any]] | None = None,
                    fps: int = 30, loop: bool = False,
                    priority: str = "Action", interpolation: str = "cubic") -> dict[str, Any]:
    """Generate game animation from independent rig-specific joint tracks.
    Use for any motion category: locomotion, fictional game combat, emotes,
    prop interactions, or custom actions. Each track starts at 0 and ends at
    duration. Keys have time, rotation (XYZ degrees) and/or translation
    (local studs). Markers have time, name and optional string value.
    Preserve authored contact times, use staggered joints and review the
    actual rig. No live Studio editing or physical contact solver.
    """
    return build_clip(_rig_names(rig), name, duration, tracks, markers, fps,
                      loop, priority, interpolation)


@mcp.tool()
def motion_design_guide(category: str = "custom") -> dict[str, Any]:
    """Suggest animation-only design and preview checks for a game motion."""
    guides = {
        "weapon": ["Inspect the game's prop and grip joints, and first/third-person camera framing.",
                   "Author distinct idle, equip, aim, stylized recoil and reload poses as needed.",
                   "Use offset recovery on torso, shoulders and prop; check hand contact and clipping.",
                   "Use visual event markers for sound, VFX or prop state changes; no gameplay logic."],
        "melee": ["Use readable anticipation, impact pose, follow-through and recovery.",
                  "Stagger torso and limb tracks; preserve balance and a clear game silhouette.",
                  "Add visual contact markers for effects; game hit detection is separate.",
                  "Preview against the game's target dummy and check clipping."],
        "locomotion": ["Author contact, passing and lift poses with matching loop endpoints.",
                       "Offset arm swing, pelvis and chest; review foot sliding and speed transitions."],
        "emote": ["Use facial/body silhouette if the rig supports it; vary timing and asymmetry.",
                  "Preserve a clear expressive pose and settle naturally."],
        "interaction": ["Inspect prop and hand alignment; author reach, contact, action and release.",
                        "Check local transforms and intersections at contact."],
        "custom": ["Define intention, key poses, contact events, anticipation and recovery.",
                   "Use independent joint timing, physically plausible local ranges and preview iterations."]
    }
    key = category.lower().strip()
    return {"category":key,"checks":guides.get(key,guides["custom"]),
            "common":["Use exported motor C0/C1 to inspect actual local axes.",
                      "Set Idle/Movement/Action priority to match runtime layering.",
                      "Prefer cubic for continuous motion; deliberate holds require authored timing.",
                      "Review in Studio. No automatic IK, motion capture or guaranteed natural result."]}


@mcp.tool()
def animation_review_checklist() -> list[str]:
    """Return a natural-motion review checklist before preview and publishing."""
    return ["Inspect actual rig joint axes and range of motion.",
            "Use anticipation, weight transfer, follow-through and asymmetric timing where appropriate.",
            "Keep feet planted during contact; check sliding and intersections from multiple angles.",
            "Use smoothstep for deliberate settling, linear for continuous movement; avoid easing every tiny pose.",
            "Check loop seam, silhouette, speed, and transition to idle.",
            "Preview and revise on the target rig; no motion-capture or IK guarantee."]


@mcp.tool()
def simulate_world_scenario(snapshot: dict[str, Any],
                            disabled_system_ids: list[str] | None = None) -> dict[str, Any]:
    """Rehearse a system outage in exported world metadata. Makes no live edits."""
    from scenario import simulate_scenario
    return simulate_scenario(snapshot, disabled_system_ids)


@mcp.tool()
def analyze_world_resilience(snapshot: dict[str, Any]) -> dict[str, Any]:
    """Rank single-system failures against exported player-journey requirements."""
    from scenario import rank_single_failures
    return rank_single_failures(snapshot)


@mcp.tool()
def rehearse_world_director(snapshot: dict[str, Any], plan: dict[str, Any]) -> dict[str, Any]:
    """Validate and rehearse a branching Director plan against the exported world."""
    from director import rehearse_director
    return rehearse_director(snapshot, plan)


if __name__ == "__main__":
    mcp.run(transport="stdio")

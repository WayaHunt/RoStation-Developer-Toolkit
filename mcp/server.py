"""Local stdio MCP tools. No Studio connection or network access is required."""
import math
from typing import Any
from mcp.server.fastmcp import FastMCP
from motion import build_clip

mcp = FastMCP("rostation-toolkit")


def _number(value: Any) -> float:
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value):
        raise ValueError("Expected a finite number")
    return float(value)


@mcp.tool()
def analyze_map(snapshot: dict[str, Any]) -> dict[str, Any]:
    """Review a rostation.map.v1 export; return review candidates, not automatic edits."""
    if snapshot.get("schema") != "rostation.map.v1":
        raise ValueError("Use Export map audit JSON in Studio")
    counts = snapshot["counts"]
    for key in ("parts", "meshParts", "uniqueMeshReferences", "unanchored", "shadowParts", "lights", "emitters", "particleRate"):
        if _number(counts[key]) < 0:
            raise ValueError("Negative count: " + key)
    examples = snapshot.get("examples", {})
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
    if rig.get("schema") != "rostation.rig.v1":
        raise ValueError("Use Export selected rig JSON")
    nodes = rig["nodes"]
    if not isinstance(nodes, list) or not 2 <= len(nodes) <= 64:
        raise ValueError("Expected 2-64 rig nodes")
    seen = set()
    for i, node in enumerate(nodes):
        name, parent = node["name"], node["parent"]
        if not isinstance(name, str) or not name or name in seen:
            raise ValueError("Invalid or duplicate rig node")
        if i == 0:
            if name != "HumanoidRootPart" or parent != "":
                raise ValueError("Expected HumanoidRootPart root")
        elif parent not in seen:
            raise ValueError("Parents must precede children")
        seen.add(name)
    return seen - {"HumanoidRootPart"}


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
    if not isinstance(name, str) or not 1 <= len(name.encode("utf-8")) <= 80:
        raise ValueError("Animation name must be 1-80 UTF-8 bytes")
    if not 1 <= fps <= 60 or easing not in {"smoothstep", "linear"}:
        raise ValueError("Invalid sample rate or easing")
    if not 2 <= len(key_poses) <= 240:
        raise ValueError("Provide 2-240 key poses")
    times, states = [], []
    state = {}
    for item in key_poses:
        t = _number(item["time"])
        if not 0 <= t <= 30 or (times and t <= times[-1]) or (not times and t != 0):
            raise ValueError("Start at zero with strictly increasing times, maximum 30 s")
        for joint, angles in item["rotations"].items():
            if joint not in allowed or not isinstance(angles, list) or len(angles) != 3:
                raise ValueError("Unknown joint or invalid rotation: " + joint)
            value = [_number(x) for x in angles]
            if any(abs(x) > 180 for x in value):
                raise ValueError("Angles must be within +/-180 degrees")
            state[joint] = value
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
    if math.ceil(duration * fps) + len(times) > 480:
        raise ValueError("Reduce fps, duration or key pose count")
    samples = sorted(set(times + [i/fps for i in range(1, math.ceil(duration*fps)) if i/fps < duration]))
    if len(samples) > 240:
        raise ValueError("Reduce fps or duration to fit 240 Studio frames")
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


if __name__ == "__main__":
    mcp.run(transport="stdio")

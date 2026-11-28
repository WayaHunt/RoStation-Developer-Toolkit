# RoStation MCP (local preview)

The stdio server exposes generate_animation, generate_motion, motion_design_guide, analyze_map and animation_review_checklist. It consumes JSON exported by Plugin.luau. It does not remotely control Studio, execute arbitrary code, upload assets or require an API key.

## Setup

Install Python 3.10+ and create a virtual environment. From the repository root:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r mcp/requirements.txt
codex mcp add rostation -- .\.venv\Scripts\python.exe mcp/server.py
```

For hosts other than Codex, use their documented stdio MCP configuration with the absolute paths to the venv Python executable and server.py. For Codex, use absolute paths if launching from another directory. The repository contains project skills under .agents/skills/; launch Codex from the repository or install the skills into a supported skills directory.

## Animation

Select one Motor6D Model with HumanoidRootPart and unique connected part names. Export selected rig JSON. Give the JSON and motion intent to the AI, which authors key poses and calls generate_animation. Paste the returned rostation.animation.v1 JSON (not an outer MCP wrapper) into the Studio plugin and import it. A new KeyframeSequence is saved to ServerStorage; review in Studio before publishing. The v1 importer supports rotational joint poses. Version 0.6.5 adds the v2 format below.

### Universal motion workflow (v0.6.5)

1. Export the target Motor6D rig from Studio. Joint metadata includes the motor name, C0/C1 matrices and part dimensions.
2. Ask the AI to use `motion_design_guide` for weapon (game prop visuals), melee, locomotion, emote, interaction or custom.
3. Author independent joint tracks based on actual joint axes. Call `generate_motion` with those tracks, optional event markers, animation priority and sample rate.
4. Paste the returned `rostation.animation.v2` JSON into the plugin. Import, preview and revise on the actual rig before publishing.

Example MCP arguments (illustrative only: replace the rig and joint names with your actual export):

```json
{
  "rig": {"schema":"rostation.rig.v1","nodes":[
    {"name":"HumanoidRootPart","parent":""},
    {"name":"Torso","parent":"HumanoidRootPart"},
    {"name":"Arm","parent":"Torso"}
  ]},
  "name":"WavePreview",
  "duration":1.2,
  "tracks":{
    "Torso":[{"time":0,"rotation":[0,0,0]},{"time":0.4,"rotation":[0,5,0]},{"time":1.2,"rotation":[0,0,0]}],
    "Arm":[{"time":0,"rotation":[0,0,0]},{"time":0.25,"rotation":[0,0,35]},{"time":0.6,"rotation":[0,0,60]},{"time":1.2,"rotation":[0,0,0]}]
  },
  "markers":[{"time":0.6,"name":"VisualCue","value":"wave"}],
  "fps":30,
  "loop":false,
  "priority":"Action",
  "interpolation":"cubic"
}
```

Every joint track starts at zero and ends at the duration. Omitted rotation or translation channels retain their previous authored value, initially zero. Local translations are limited to +/-10 studs per axis; XYZ Euler rotations to +/-180 degrees. Avoid adjacent jumps exceeding 180 degrees. Cubic interpolation uses shape-preserving scalar tangents, not quaternion rotation or IK. Other choices are linear and smoothstep. Loop endpoints must match. Exact authored key and marker times are retained, with a 240-frame cap. Priority and event markers are imported, not wired to gameplay automatically.

The importer still builds a full rig pose hierarchy, with neutral transforms for unanimated joints. It does not implement per-limb masking, runtime crossfades, world root motion, automatic foot/hand contact, bone-based rigs, motion capture or publishing. Test animations against the existing game animation stack.

### Regression tests

Run the standard-library unit tests without the MCP package:

```powershell
python -m unittest discover -s mcp -p "test_*.py" -v
```

These cover compiler timing, markers, cubic bounds, loop endpoints and validation. Studio and MCP integration tests remain pending.

## Map

Select the area to inspect and export map audit JSON. Pass it to analyze_map. Review candidates; actual scene edits need a separately connected Studio MCP server or manual Studio actions. The included map skill tells the agent to inspect, obtain approval and measure changes rather than invent optimizations.

Runtime Studio and end-to-end MCP tests are pending. See the repository README for manual checks.

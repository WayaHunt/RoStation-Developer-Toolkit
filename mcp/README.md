# RoStation MCP (local preview)

The stdio server exposes generate_animation, analyze_map and animation_review_checklist. It consumes JSON exported by Plugin.luau. It does not remotely control Studio, execute arbitrary code, upload assets or require an API key.

## Setup

Install Python 3.10+ and create a virtual environment. From the repository root:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r mcp/requirements.txt
codex mcp add rostation -- .\.venv\Scripts\python.exe mcp/server.py
```

For hosts other than Codex, use their documented stdio MCP configuration with the absolute paths to the venv Python executable and server.py. For Codex, use absolute paths if launching from another directory. The repository contains project skills under .agents/skills/; launch Codex from the repository or install the skills into a supported skills directory.

## Animation

Select one Motor6D Model with HumanoidRootPart and unique connected part names. Export selected rig JSON. Give the JSON and motion intent to the AI, which authors key poses and calls generate_animation. Paste the returned rostation.animation.v1 JSON (not an outer MCP wrapper) into the Studio plugin and import it. A new KeyframeSequence is saved to ServerStorage; review in Studio before publishing. The current importer supports rotational joint poses only, not root translation, IK, skinned bones, motion capture, or animation asset upload.

## Map

Select the area to inspect and export map audit JSON. Pass it to analyze_map. Review candidates; actual scene edits need a separately connected Studio MCP server or manual Studio actions. The included map skill tells the agent to inspect, obtain approval and measure changes rather than invent optimizations.

Runtime Studio and end-to-end MCP tests are pending. See the repository README for manual checks.

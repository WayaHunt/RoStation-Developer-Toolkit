# RoStation MCP and Director Workspace v1.0.0

RoStation includes two optional Python entry points. The MCP server exchanges exported JSON with an agent host and performs local analysis or motion compilation. The Director Workspace opens a local browser interface for world rehearsal and optional generation with the user's own OpenAI API key. Neither entry point directly controls Roblox Studio or publishes assets.

Road creation, building creation, and Motion Lab editing run in the Studio plugin. They do not require Python or an API key.

## MCP setup

Use Python 3.10 or later. The MCP server requires the package in `mcp/requirements.txt`. From the repository root on Windows:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r mcp/requirements.txt
codex mcp add rostation -- .\.venv\Scripts\python.exe mcp/server.py
```

The final line preserves the project's existing Codex registration example. For another MCP host, follow its documented stdio server configuration. Set the command to the absolute path of the virtual environment's Python executable and the argument to the absolute path of `mcp/server.py`. Use absolute paths for Codex too when it may launch from another directory.

For example, Windows paths may be `C:\Tools\RoStation\.venv\Scripts\python.exe` and `C:\Tools\RoStation\mcp\server.py`; macOS/Linux use the equivalent `.venv/bin/python` and server paths. Do not put a key in the MCP command or arguments: this MCP server makes no OpenAI requests and needs no API key. An AI host's own model usage is separate.

Project guidance is provided in `.agents/skills/`. Use a host that supports those project skills, or follow its documented skill installation process. This setup does not create, install, or fund an API key.

## The eight MCP tools

Parameter names match `server.py`. Omit optional arguments to use the shown defaults.

| Tool and arguments | Input | Result |
| --- | --- | --- |
| `analyze_map(snapshot)` | `rostation.map.v1` | `rostation.map-review.v1`: candidates, counts, mesh samples, measurement guidance |
| `generate_animation(rig, name, key_poses, fps=24, loop=False, easing="smoothstep")` | `rostation.rig.v1` and shared key poses | `rostation.animation.v1`: rotational frames |
| `generate_motion(rig, name, duration, tracks, markers=None, fps=30, loop=False, priority="Action", interpolation="cubic")` | `rostation.rig.v1` and independent tracks | `rostation.animation.v2`: rotations, local translations, priority, markers |
| `motion_design_guide(category="custom")` | Category text | Object with `category`, `checks`, `common`; no schema discriminator |
| `animation_review_checklist()` | No arguments | List of review strings |
| `simulate_world_scenario(snapshot, disabled_system_ids=None)` | `rostation.world.v1`, optional failed IDs | `rostation.scenario.v1`: availability, newly affected systems, lost capabilities, explanations |
| `analyze_world_resilience(snapshot)` | `rostation.world.v1` | `rostation.failure-ranking.v1`: ranked single-system failures |
| `rehearse_world_director(snapshot, plan)` | `rostation.world.v1`, `rostation.director.v1` | `rostation.director-rehearsal.v1`: validated plan, stage simulations, restoration comparisons |

These tools do not execute supplied code, infer every dependency from scripts, or change the live game. Motion tools compile authored poses; they do not independently call a language model.

## World rehearsal and branching Director

1. In Studio's World tab, capture the intended scope and declare each system's ID, provided capabilities, required capabilities, and initial availability.
2. Export `rostation.world.v1`. Use actual project exports for decisions; `examples/world-demo.json` is a demonstration.
3. Call `simulate_world_scenario` with IDs to disable, or `analyze_world_resilience` to rank single failures.
4. Author a `rostation.director.v1` plan and call `rehearse_world_director`. The browser workspace can also load an existing plan or generate one through its optional API connection.

Requirements are AND: a system needs every declared requirement. Alternative providers are OR: any active provider supplies the capability. An unsupported dependency cycle cannot activate itself. Results distinguish pre-existing unavailability from newly affected systems. This is a deterministic calculation over declared metadata, not execution of gameplay scripts.

Director plans contain 2-8 stages, one entry, reachable branches, and at least one terminal stage. Cycles, unknown system IDs, and missing choice targets are rejected. Each stage's `disabled_system_ids` is the complete outage state for that stage, not a change to the previous stage. A choice selects another validated stage; it does not enable or disable scripts in Studio.

See [the world schema](../docs/WORLD_SCHEMA.md) and [the branching example](../examples/director-demo.json). Availability uses the full accepted graph. Long explanation paths and per-system provider samples are bounded, as described in the result's notes.

## Animation workflow

Select one connected Motor6D Model rooted at `HumanoidRootPart`, with unique connected part names and at most 64 parts. In Studio's Data tab, use **Export selected rig JSON**. The export includes child-part names, hierarchy, motor names, C0/C1 matrices, and part dimensions.

Give an agent the actual rig export and motion intent. It can use `motion_design_guide` for `weapon` (game-prop visuals), `melee`, `locomotion`, `emote`, `interaction`, or `custom`, then author tracks and call `generate_motion`. Paste the inner returned `rostation.animation.v2` object into Studio's animation JSON box, not the outer MCP wrapper.

The importer creates a KeyframeSequence in ServerStorage with Undo support. Select that sequence and use Motion Lab to adjust frames, poses, timing, markers, and variations. The legacy v1 rotational format remains supported.

### Independent-track example

This illustrates argument structure. Replace the synthetic rig and joint names with a real export before using it for a character.

```json
{
  "rig": {
    "schema": "rostation.rig.v1",
    "nodes": [
      {"name": "HumanoidRootPart", "parent": ""},
      {"name": "Torso", "parent": "HumanoidRootPart"},
      {"name": "Arm", "parent": "Torso"}
    ]
  },
  "name": "WavePreview",
  "duration": 1.2,
  "tracks": {
    "Torso": [
      {"time": 0, "rotation": [0, 0, 0]},
      {"time": 0.4, "rotation": [0, 5, 0]},
      {"time": 1.2, "rotation": [0, 0, 0]}
    ],
    "Arm": [
      {"time": 0, "rotation": [0, 0, 0]},
      {"time": 0.25, "rotation": [0, 0, 35]},
      {"time": 0.6, "rotation": [0, 0, 60]},
      {"time": 1.2, "rotation": [0, 0, 0]}
    ]
  },
  "markers": [{"time": 0.6, "name": "VisualCue", "value": "wave"}],
  "fps": 30,
  "loop": false,
  "priority": "Action",
  "interpolation": "cubic"
}
```

Every track starts at zero and ends at `duration`. Omitted rotation or translation channels hold their previous authored value, initially zero. Use XYZ Euler rotations within +/-180 degrees and local translations within +/-10 studs per axis. Adjacent Euler jumps over 180 degrees are rejected by the v2 compiler. Loop endpoints must match exactly.

Linear, smoothstep, and shape-preserving scalar cubic interpolation are available. Authored keys and marker times are retained, with a combined maximum of 240 frames and 30 seconds. At 30 FPS, 8 seconds already needs 241 frames including both endpoints, so lower FPS or duration. Markers are timing data; gameplay handlers are not created automatically.

The importer builds the full pose hierarchy, using neutral transforms for unanimated joints. Automatic IK, foot/hand contact solving, world root motion, bone-rig import, per-limb masking, motion capture, and automatic publishing are not included. Review playback on the actual rig and its animation stack. Motion Lab's local-X mirror assumes symmetric joint axes; reverse retains authored easing; loop repair matches the final pose to the first without solving velocity continuity.

Motion Lab also imports accessible Animation IDs through Roblox's official AnimationClipProvider. It edits KeyframeSequence assets, not CurveAnimation, and does not bypass account or experience permissions. Publish edited assets through the official Studio workflow with appropriate ownership permissions.

## Optional local Director Workspace

The browser companion needs Python 3.10+ and the standard library only. It does not require the MCP package.

- Windows: double-click `Start-Director.bat` in the release folder.
- Any supported system: run `python mcp/director_app.py` from the project root. Use `python3` if that is your installed Python 3 command.
- macOS/Linux: `sh start-director.sh` is also provided.

Open the printed loopback address, normally `http://127.0.0.1:8766`. Use that exact address. `--port 8767` selects another port; `--no-browser` starts without opening a tab. Stop the terminal process with Ctrl+C. Closing the browser tab alone does not stop it.

Without a key, load example or exported worlds, calculate outages, rank failures, and rehearse existing branching plans. This does not run a local language model.

For optional generation, open Connection, enter your own OpenAI API key, and select an accessible model supporting Structured Outputs. The default is `gpt-6.2-sol`. The app may also read a user-supplied `OPENAI_API_KEY` environment variable at startup. It does not create keys or write them to disk. Entered keys stay in the running process's memory; use Clear key or terminate the process to remove that value. Clearing it does not revoke the provider key or erase a separately configured environment variable.

Connecting a key does not make a paid model request. Generation requires the consent checkbox and generate button, then sends the prompt and world/rig data to OpenAI. API billing and project access are separate from a ChatGPT subscription. Each action makes at most one request with `store:false`; there are no automatic retries. Requests use a 90-second network timeout and a 12,000 output-token cap. These are not a fixed-price budget or a guarantee of no provider-side retention. Check API usage before repeating a timed-out generation.

Director output is locally validated and rehearsed. Motion output is checked against the actual rig and compiled to v2 JSON. Refusal, incomplete output, invalid output, unavailable models, and authentication or quota failures are reported without exposing the key or raw provider response. No result is automatically applied to Studio.

Official references: [Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs), [GPT-6.2 Sol](https://developers.openai.com/api/docs/models/gpt-6.2-sol), [AnimationClipProvider](https://create.roblox.com/docs/reference/engine/classes/AnimationClipProvider).

## Map review

Export `rostation.map.v1` for a selected area and call `analyze_map(snapshot)`. Results identify review candidates from counts and reference samples. Repeated mesh IDs may be beneficial reuse; the tool does not merge or delete objects based on them. It does not measure triangles, draw calls, FPS, or memory. Measure before and after real optimization in Studio on target hardware.

## Validation and release status

Run tests from the project root:

```powershell
python -m unittest discover -s mcp -p "test_*.py" -v
```

Core motion, world, Director, local HTTP, and mocked API tests use the standard library. MCP wrapper tests skip if its optional package is absent. No test reads a real API key or makes a paid API request.

Local Python tests and a real stdio MCP initialize/list/call smoke test passed, including v1/v2 animation, world simulation, failure ranking, and Director rehearsal. Actual Roblox Studio UI, Undo, generated geometry, rig playback, permission-dependent asset imports, and live OpenAI requests remain untested in this preparation environment. This is the v1.0.0 source release; Roblox Creator Store publication is separate. Complete the root documentation's Studio checks in a project copy before production use.

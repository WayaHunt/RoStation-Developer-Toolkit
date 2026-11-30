# RoStation Developer Toolkit 1.0

**A Roblox Studio workbench for building worlds, editing motion, and rehearsing gameplay systems.**

Roads, buildings, animation editing, project inspection and layout tools run locally without AI. The optional Director workspace uses your own OpenAI API key for branching scenario design and rig-specific motion authoring. The toolkit supports multiple game genres and is not tied to an RP framework.

**한국어 설치 및 사용 안내: [START_HERE_KO.md](START_HERE_KO.md).**

## Download v1.0.0

[Open the v1.0.0 release](https://github.com/WayaHunt/RoStation-Developer-Toolkit/releases/tag/v1.0.0) for the complete ZIP, `RoStation-Toolkit.rbxmx`, bundled `Plugin.luau`, and SHA-256 checksums. The complete ZIP includes the optional local Director, examples, and both installation guides.

## Version 1.0 workspaces

| Workspace | Capability | API key |
| --- | --- | --- |
| Build / Road | Sampled spline roads from ordered waypoint Parts, with lanes, edge markings and optional sidewalks | No |
| Build / Building | Hollow modular shell, open entrance, glazed facade, floors and switchback stairs with floor openings | No |
| Motion Lab | Keyframe timeline, pose/timing/marker edits, duplicate, retime, reverse, mirror and loop endpoint repair | No |
| Animation import | Import accessible KeyframeSequence assets through official Studio APIs | No |
| What-If Lab | Declare gameplay capabilities, rehearse outages, trace consequences and compare single-system failures | No |
| World Director | Generate bounded branching scenarios from a brief and exported world, then validate every stage | Yes |
| Motion Director | Generate rig-specific joint tracks from a prompt, then compile validated v2 animation JSON | Yes |
| Inspect / UI / Data | Asset/script/scene/remote/map inventory, object search and rename, UI alignment/distribution, rig/map exports | No |

The Studio panel has a grayscale gradient theme, six work tabs and a persistent report area. The optional local Director has a matching responsive grayscale interface. See [release notes](release-notes/v1.0.0.md).

## Install in Studio

1. Open a disposable Roblox Studio place in edit mode.
2. Create a temporary Script in ServerStorage and paste the root **Plugin.luau** into it. The root file already includes all extensions.
3. Select the Script, choose **Plugins > Save as Local Plugin**, and save it as RoStation Toolkit.
4. Delete the temporary Script and open **RoStation > Toolkit** in the Plugins toolbar.

`RoStation-Toolkit.rbxmx` is also supplied as an importable Script model containing exactly the same bundled source. Use one installed copy to avoid duplicate toolbars. Do not use the plugin as a runtime game Script.

## Optional local Director

Requires Python **3.10+**. This workspace uses the Python standard library; no pip packages are required.

On Windows, double-click `Start-Director.bat`. On macOS/Linux:

```sh
python3 mcp/director_app.py
```

The browser opens `http://127.0.0.1:8766`. Use `--port 8767` if the port is occupied. The server binds only to 127.0.0.1. Stop its terminal with Ctrl+C when finished.

Use the offline example button to explore branching scenarios without a key. To generate, open **Connection**, enter your own OpenAI API key and choose a model your project can access. The editable default is `gpt-6.2-sol`. Clicking a generation button sends the prompt and the provided world or rig JSON to OpenAI and can incur API charges. ChatGPT subscription billing and API usage are separate.

Keys remain in the running process memory, never in Roblox attributes, project files, browser localStorage or API responses. A key explicitly provided through the user's process environment as `OPENAI_API_KEY` is also supported. Closing the browser alone does not stop the local server. Requests use strict structured output, are locally validated, and are not automatically retried.

World Director creates an interactive design/rehearsal artifact. It does not install quests or execute game events. Motion Director produces JSON that can be imported through Studio's Data tab and edited in Motion.

## Offline tools

### Road Builder

Place 2–48 waypoint BaseParts in Workspace. Assign every point a distinct numeric `RouteIndex`, or use distinct sortable names such as `01`, `02`, `03`. Select the points, configure width/lanes/spacing/sidewalks, then **Preview road plan** and **Build previewed road**.

Preview reports geometry counts and dimensions. Build inserts an anchored Model under one undo recording. Changed inputs or waypoint state require a new preview. The road follows Catmull–Rom samples. Sharp bends, crossings and collisions with the existing map need inspection; intersection solving, traffic AI and terrain grading are not included. Temporary waypoint Parts remain unchanged and may need hiding or moving afterward.

### Building Builder

Select an upright placement Part: its upper face is the floor plane and its front (-Z) faces the entrance. With no selection, build at the world origin. Configure width, depth, floors and floor height; preview, then build. Upper floors have real stairwell openings. Test entry width, stair travel and collision using your actual game character.

### Motion Lab

Select a KeyframeSequence, Keyframe or Pose and use **Load Explorer selection**. The timeline selects a frame. Read an exact Pose name, then edit local XYZ rotation/translation, frame time or markers. These direct edits support undo and affect the loaded clip; use **Duplicate clip for editing** to keep an independent original.

Retime, reverse, mirror and endpoint-matching operations produce new sequences. Mirroring assumes symmetric local joint axes and standard left/right names. Loop repair matches endpoint poses; it is not an IK, foot-contact or velocity-continuity solver. Imported assets must be accessible through Studio and in KeyframeSequence form. Publish edited assets with Roblox's Animation Editor and the appropriate account or group.

## What-If / World Director

Register actual objects with `RoStationSystemId`, `RoStationProvides`, `RoStationRequires` and `RoStationEnabled`. Capture their containing scope and compare normal availability with hypothetical failures. Multiple requirements use AND; alternative providers of a capability use OR. Unsupported dependency cycles remain blocked.

The plugin refreshes its captured scope, separates preexisting blockers from new scenario effects, selects impacted objects and exports `rostation.world.v1`. A causal path is illustrative; provider information covers alternatives. Large diagnostics are explicitly sampled without approximating availability.

Director plans contain 2–8 reachable stages in an acyclic graph. Each stage has a complete set of disabled system IDs. Unknown IDs, invalid targets and unreachable stages are rejected. Recovery compares restoring one failed system at a time; it is not a globally optimized repair schedule. These calculations use declared relationships, not inferred code behavior or measured gameplay.

See [world and Director schemas](docs/WORLD_SCHEMA.md).

## MCP

The optional stdio MCP server exposes eight JSON-based tools without an API key. It does not remotely control Studio. See [mcp/README.md](mcp/README.md).

Existing `.agents/skills/` instructions for animation authoring and map review are preserved. No credentials are included.

## Build and validate

Editable Studio source is in `studio/ToolkitMain.luau`, `studio/Builders.luau` and `studio/MotionEditor.luau`. The root `Plugin.luau` and `.rbxmx` are generated from those sources.

```sh
python scripts/build_release.py --bundle-only
python -m pip install -r mcp/requirements.txt
python -m unittest discover -s mcp -p "test_*.py" -v
node --check mcp/web/app.js
node tests/test_frontend_state.cjs
python scripts/check_studio_logic.py
python scripts/build_release.py
```

The Studio logic check requires the system Lua 5.4 library. It compiles the deliberately shared Lua syntax subset and compares the exact embedded WorldLab engine with Python. It does not exercise Roblox APIs, rendering, physics, animation playback or undo.

See [VALIDATION.md](VALIDATION.md) for executed checks and [STUDIO_CHECKLIST.md](STUDIO_CHECKLIST.md) for remaining Studio release checks.

The GitHub release workflow checks the Python and JavaScript tests, compares the shared Lua engine, verifies generated source, and builds the release archive before publishing. Changes to `VERSION` or the release workflow/helper on `main` trigger it; it can also be run manually from Actions. It publishes the exact checked commit and does not overwrite an existing version.

## Release status and scope

This is the **v1.0.0 source release**. Roblox Creator Store publication is separate. Local automated checks and mocked API contract tests were run. Live paid API generation and Roblox Studio runtime verification remain to be performed in the user's environment. Complete the Studio checklist in a copy of your project before production use.

The toolkit makes no world-first claim. Its focus is a cohesive workflow combining offline creation, editable motion, explicit gameplay dependency rehearsal and optional AI design.

## License

MIT. Keep the original [LICENSE](LICENSE) and copyright notice when redistributing.

## Official references

- [Roblox Studio plugins](https://create.roblox.com/docs/studio/plugins)
- [Roblox ChangeHistoryService](https://create.roblox.com/docs/reference/engine/classes/ChangeHistoryService)
- [Roblox AnimationClipProvider](https://create.roblox.com/docs/reference/engine/classes/AnimationClipProvider)
- [OpenAI Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)
- [OpenAI Responses API](https://developers.openai.com/api/reference/resources/responses/methods/create)
- [GPT-6.2 Sol](https://developers.openai.com/api/docs/models/gpt-6.2-sol)

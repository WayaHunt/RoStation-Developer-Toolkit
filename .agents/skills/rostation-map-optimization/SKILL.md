---
name: rostation-map-optimization
description: Analyze Roblox map and mesh statistics, plan reversible optimizations and measure results using RoStation and connected Studio MCP tools.
---

# Map optimization workflow

1. Determine the target map area, device class and performance goal. Never inspect or modify unrelated areas.
2. Use Studio MCP discovery to find actual scene inspection and profiling capabilities. Alternatively export map audit JSON from the RoStation plugin. Call analyze_map on the export for review candidates.
3. Separate measured metrics from inventory. Repeated mesh IDs can indicate beneficial asset reuse. No triangle count, FPS, memory, or draw-call claim without actual measurement.
4. Identify candidate decorative meshes, static parts, lights and emitters. Inspect exact objects and dependencies using available Studio MCP tools. Do not automatically anchor physics objects, disable gameplay collisions, delete objects, merge models, alter terrain or modify scripts.
5. Propose a small reversible batch with exact object paths, old/new property values, rationale, gameplay impact and validation. Ask before applying changes that could affect visuals, physics or gameplay. Use actual MCP tools only if they support the requested edits and the user has approved the scope; otherwise provide manual steps.
6. Measure baseline and after under equivalent camera, device, graphics settings and gameplay. Use Studio profiling tools when available. Check navigation, interactions, physics and art quality; revert regressions.
7. Report changed objects and measured results separately from suggestions. Preserve backups and use undo/rollback. Never fabricate benchmark gains or claim edits without tool confirmation.

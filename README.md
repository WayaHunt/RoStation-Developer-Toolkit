# RoStation Developer Toolkit

A small, local-only Roblox Studio plugin for inspecting selected objects and aligning UI elements. No API key, HTTP requests, or paid service is required.

## Features (v0.2.0)
- Scan asset references (images, meshes, textures, sounds, animations, and effects).
- Audit script line counts and simple review markers without modifying source.
- Count scene instances by class.
- Align selected sibling GuiObjects to left, top, right, bottom, or shared horizontal/vertical centers, with undo support.
- Inspect duplicate sibling names within the selected scope.
- Inventory RemoteEvent, RemoteFunction, and UnreliableRemoteEvent instances.
- Filter and clear local reports.

## Install from source
1. Open Roblox Studio in edit mode.
2. Create a Script in ServerStorage and paste the contents of `Plugin.luau` into it.
3. Right-click the Script in Explorer and choose **Save as Local Plugin**. Name it RoStation Toolkit.
4. Delete the temporary Script from ServerStorage after saving.
5. Open the Plugins tab and click RoStation > Toolkit.

## Usage
Select a model, folder, or other objects in Explorer, then choose a scan. Scans include selected objects and descendants; overlapping selections are deduplicated. For alignment, select two or more unrotated sibling GUI objects under the same parent without automatic layout or local UI scaling. Press Ctrl+Z to undo.

## Limitations
Asset scanning lists references, not asset files or ownership permissions. Script audits are heuristics, not a syntax checker. Instance counts are not runtime profiling. UI alignment is intended for simple, unscaled layouts. Remote inventory does not test server-side authorization. Duplicate names are not necessarily bugs. No runtime Studio testing has yet been performed on this preview.

## Manual smoke test before publishing
- Select a Folder containing an Animation and Sound with asset IDs; verify the asset report lists both.
- Select a Script with a TODO marker; verify line counts and marker reporting.
- Select a model and one of its descendants together; verify counts are not duplicated.
- Select two plain sibling Frames with different X/Y offsets; try all six alignment modes, then undo each action. Verify centers align to the selection bounding box.
- Try alignment with one object or a UIListLayout parent; verify a clear error is shown.
- Select a folder with two identically named children and one RemoteEvent; check the corresponding reports.
- Filter a report using a partial name; clear the filter and confirm the original report returns.
- Try alignment under a scaled ancestor or a parent with AutomaticSize enabled; verify a clear error.
- Close and reopen the plugin and verify the toolbar toggle works.

## Contributing
Report reproducible issues and feature suggestions using GitHub Issues. Include Studio version, steps, and expected behavior. Do not include private source or credentials.

## License
MIT. See the LICENSE in the repository.

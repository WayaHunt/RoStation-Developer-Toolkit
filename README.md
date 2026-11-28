# RoStation Developer Toolkit

A small, local-only Roblox Studio plugin for inspecting selected objects and aligning UI elements. No API key, HTTP requests, or paid service is required.

## Features (v0.5.0)
- Scan asset references (images, meshes, textures, sounds, animations, and effects), with repeated-reference counts.
- Find and select objects using an asset ID or exact reference URL within the selected scope.
- Audit script line counts and simple review markers without modifying source.
- Review text patterns for dynamic code execution, numeric module imports, and request-like calls; report paths and line numbers without printing source text.
- Inspect explicitly hidden and zero-sized UI objects in the current Studio preview.
- Count scene instances by class.
- Align selected sibling GuiObjects to left, top, right, bottom, or shared horizontal/vertical centers, with undo support.
- Inspect duplicate sibling names within the selected scope.
- Inventory RemoteEvent, RemoteFunction, and UnreliableRemoteEvent instances.
- Distribute three or more sibling GUI objects with equal horizontal or vertical gaps, with undo support.
- Filter and clear local reports; very long reports are truncated.

## New in v0.5.0

- Object search: select a scope, enter a case-insensitive name substring and/or exact class name, and select matching objects. No matches leaves the selection unchanged.
- Batch rename: select only the objects to rename, enter a prefix and/or suffix, preview, then apply. Changing the selection or rename inputs invalidates the preview; hierarchy changes and sibling-name collisions are checked again before applying. Undo with Ctrl+Z.
- Part configuration inspection: list selected-scope BaseParts that are unanchored or non-colliding. These may be intentional.

Batch rename does not update name-based script references. Test on a disposable copy first. Service roots and detached objects are excluded; names exceeding 100 bytes are rejected.

### Additional manual smoke tests (pending)
- Search a folder for a partial object name, an exact class, both conditions, and a missing name.
- Preview a prefix/suffix rename; verify no changes occur until Apply. Apply, then undo.
- Change the selection or input after preview and confirm Apply is rejected. Test a sibling-name collision before and after preview.
- Inspect anchored and unanchored parts with different collision settings and confirm the counts.
- Run the earlier smoke tests to check regressions.

## Install from source
1. Open Roblox Studio in edit mode.
2. Create a Script in ServerStorage and paste the contents of `Plugin.luau` into it.
3. Right-click the Script in Explorer and choose **Save as Local Plugin**. Name it RoStation Toolkit.
4. Delete the temporary Script from ServerStorage after saving.
5. Open the Plugins tab and click RoStation > Toolkit.

## Usage
Select a model, folder, or other objects in Explorer, then choose a scan. Scans include selected objects and descendants; overlapping selections are deduplicated. For alignment, select two or more unrotated sibling GUI objects under the same parent without automatic layout or local UI scaling. For distribution, select at least three siblings with enough space in their combined bounds for non-overlapping placement. Press Ctrl+Z to undo. To locate assets, select the search scope, enter a numeric ID or exact reference URL, then click **Select objects using asset**. No matches leaves the selection unchanged.

## Limitations
Asset scanning lists references, not asset files or ownership permissions. Script audits are heuristics, not a syntax checker. Instance counts are not runtime profiling. UI alignment is intended for simple, unscaled layouts. Remote inventory does not test server-side authorization. Duplicate names are not necessarily bugs. Sensitive-pattern review is a text heuristic, not a security scanner: comments and unrelated methods may match, and indirect/multiline calls may be missed. Repeated assets and hidden UI may be intentional; size observations depend on the Studio preview. Reports may truncate at 48,000 bytes before the truncation notice. No runtime Studio testing has yet been performed on this preview.

## Manual smoke test before publishing
- Select a Folder containing an Animation and Sound with asset IDs; verify the asset report lists both.
- Select a Script with a TODO marker; verify line counts and marker reporting.
- Select a model and one of its descendants together; verify counts are not duplicated.
- Select two plain sibling Frames with different X/Y offsets; try all six alignment modes, then undo each action. Verify centers align to the selection bounding box.
- Try alignment with one object or a UIListLayout parent; verify a clear error is shown.
- Select a folder with two identically named children and one RemoteEvent; check the corresponding reports.
- Filter a report using a partial name; clear the filter and confirm the original report returns.
- Try alignment under a scaled ancestor or a parent with AutomaticSize enabled; verify a clear error.
- Select two same-name Sounds with the same SoundId; verify two references and one repeated value.
- Search for that numeric asset ID and verify both objects are selected. Search for an absent ID and verify selection is unchanged.
- Inspect a script with a literal numeric require, loadstring or RequestAsync in a test-only comment; verify line numbers and labels appear, but source text does not.
- Inspect a hidden Frame and a zero-sized Frame in a current preview; confirm the flags.
- Distribute three plain sibling Frames with unequal sizes and adequate space; verify equal gaps on each axis, then undo. Check insufficient-space rejection.
- Close and reopen the plugin and verify the toolbar toggle works.

## Contributing
Report reproducible issues and feature suggestions using GitHub Issues. Include Studio version, steps, and expected behavior. Do not include private source or credentials.

## License
MIT. See the LICENSE in the repository.

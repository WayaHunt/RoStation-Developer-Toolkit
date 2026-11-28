# Changelog

## v0.6.5 - Universal Motion Preview

- Added independent joint tracks and shape-preserving cubic interpolation alongside linear and smoothstep options.
- Added rig motor metadata, local joint translation, configurable priority and timeline markers.
- Added generate_motion and motion_design_guide MCP tools.
- Expanded natural animation skill for game weapon props, melee, locomotion, emotes, interactions and custom motion.
- Preserved the v1 JSON import and previous map optimization tools.
- Added compiler unit-test source and usage documentation.

Limitations: no automatic contact solving, IK, root motion, bone rigs, per-limb masking, or live Studio control in the local MCP server. Studio preview, integration and regression test execution are pending.


## v0.6.0 - Mesh, Map & AI Animation Preview

### Added
- Mesh/map inventory and structured audit JSON with scoped review examples.
- Animation reference and KeyframeSequence inventory.
- Motor6D rig export and validated rotational KeyframeSequence import with undo.
- Local stdio Python MCP server for map review, key-pose interpolation and animation review.
- Agent skills for natural animation and measured, reversible map optimization.

### Limitations
- No direct live Studio control in the local MCP server. A separate Studio MCP connection is required for live edits.
- No measured triangle counts, FPS, memory, or guaranteed optimization gains.
- No motion capture, IK, root translation, bone animation, or automatic asset publishing.
- Studio and end-to-end MCP runtime testing pending.


## v0.5.0 - Object Workflow Update

### Added
- Case-insensitive object-name and exact-class search within selected objects and descendants.
- Prefix/suffix batch rename with preview, selection and hierarchy validation, collision checks, and undo recording.
- Read-only BasePart anchoring and collision configuration inventory.

### Notes
- Rename applies only to explicitly selected objects, not their descendants.
- Name-based code references are not automatically updated.
- Studio runtime and regression tests remain pending.


## v0.4.0 - Combined development preview

This update combines the planned v0.3.0 and v0.4.0 feature groups in one version. v0.3.0 is not a separately published release.

### Added
- Repeated asset-reference counts and asset ID / exact URL lookup within selected objects.
- Selection of matching asset objects without changing the selection when no matches are found.
- Read-only sensitive-script-pattern review with script paths, line numbers and labels rather than source text.
- UI visibility and zero-size inspection.
- Equal-gap horizontal and vertical distribution of three or more sibling GUI objects, with undo.

### Fixed / improved
- Asset scan now deduplicates properties per instance rather than collapsing distinct same-name instances.
- Very long reports are truncated on a UTF-8 boundary.
- Updated documentation and manual smoke tests.

### Known limitations
- Studio runtime testing is pending.
- Script findings are text heuristics, not verified vulnerabilities.
- UI observations depend on the current preview; distribution requires simple unscaled layouts and enough space.

## v0.2.0 - Previous source version

- Expanded alignment to six directions, added duplicate sibling name inspection and remote instance inventory.
- Added report filtering and clearing.

## v0.1.0 - Initial source version

- Asset reference scanning, script auditing, scene counts, basic UI alignment and undo support.

Earlier source versions are listed here for development history; published GitHub releases are not asserted.

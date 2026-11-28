---
name: rostation-animation
description: Create and refine natural Roblox Motor6D rig animations with RoStation MCP, key poses, timing and Studio preview.
---

# Natural animation workflow

1. Ask for motion intent, duration, loop, target rig and animation style if absent. Inspect the actual rig through the user's connected Studio MCP tools or request RoStation's Export selected rig JSON. Never invent joint names or axes.
2. Identify contact poses, weight shifts, anticipation, action, overlap and recovery. Use subtle asymmetry, delayed secondary joints and physically plausible limits. For locomotion explicitly check foot contact and sliding.
3. Author sparse joint rotations in degrees relative to the rig's neutral pose. Inspect orientation and joint limits; do not assume all custom rigs use the same axes. Keep root motion out of this rotation-only workflow. For loops match the first and final pose.
4. Call the RoStation MCP generate_animation tool with the rig export and authored key_poses. Select smoothstep for deliberate poses or linear for continuous movement; use 24 fps as a starting point, respecting the 240-frame cap.
5. If connected Studio MCP can safely import the returned JSON, use its documented capabilities with user permission. Otherwise ask the user to paste the returned JSON into the RoStation plugin and click Import keyframe sequence to ServerStorage. Never claim live Studio access unless a tool confirms it.
6. Preview on the actual rig, inspect silhouette and timing from multiple angles, adjust foot contact, clipping and transitions, and iterate. This is keyframe assistance, not motion capture, IK or guaranteed natural movement.
7. Keep publication separate. Only publish an animation asset when the user requests it and the connected tools support that action.

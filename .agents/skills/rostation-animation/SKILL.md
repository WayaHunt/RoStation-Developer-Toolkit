---
name: rostation-animation
description: Design natural game animations for Roblox Motor6D rigs, including weapon props, melee, locomotion, emotes and interactions, using independent joint tracks and RoStation MCP.
---

# Natural animation workflow

1. Establish the desired game motion, rig, duration, camera perspective, priority and loop requirement. Inspect the actual rig through a connected Studio MCP tool or Export selected rig JSON. Use joint names, C0/C1 matrices and part sizes; never assume custom-rig axes.
2. Call motion_design_guide for the category (weapon, melee, locomotion, emote, interaction, custom). Choose key silhouettes, contact events, anticipation, action, overlap and recovery. Use separate joint tracks and timing, not one global tween.
3. Use the motion categories below as artistic guidance only. For any action keep movement physically plausible within the actual rig's joint limits; avoid clipping, excessive rotation, abrupt direction changes, foot sliding and robotic synchronization.
4. Author each animated joint's track from time zero to the clip duration with at least two keys. Use local XYZ rotations in degrees and optional local translation in studs. Omitted channels hold their previous value. Preserve exact authored contact times and use markers for audiovisual events. Match first and last poses for loops.
5. Call generate_motion with the actual rig JSON, authored tracks, markers, desired priority and interpolation. Prefer cubic for continuous motion, smoothstep for deliberate settling, linear for constant timing. Choose a sample rate that fits the 240-frame cap. Do not use Euler wrap jumps greater than 180 degrees between adjacent keys.
6. Import the returned rostation.animation.v2 JSON using the Studio plugin or the documented capabilities of a separately connected Studio MCP. Do not claim live access without a confirmed connection. Preview from multiple camera angles and inspect contacts, silhouettes and loop seams; revise until the motion meets the game design.
7. Preview transitions against idle and other tracks. Runtime blending, IK, grip constraints, camera effects, gameplay hit detection and asset publishing are separate tasks. Only publish when the user requests it and tools support the action.

## Motion categories

- **Weapon/prop game animation:** inspect the actual game's prop joints and grip attachments. Design idle, equip, aim transitions, stylized recoil and reload visuals as separate clips. Keep support-hand/prop contact visually consistent, stagger torso and prop recovery, inspect first- and third-person framing. Mark visual effects, audio or prop state events. Do not modify gameplay logic in an animation-only task.
- **Melee:** create readable anticipation, impact pose, follow-through and recovery. Use staggered pelvis, torso and limb tracks, silhouette and balance checks. Mark visual impact for VFX; damage logic is separate.
- **Locomotion:** use contact, passing and lift poses; check foot contact, pelvis motion, asymmetry, matching loop endpoints and movement speed.
- **Emotes:** emphasize readable silhouettes, expressive timing, small secondary actions and a natural settle.
- **Interactions:** use reach, contact, action and release phases; inspect hand/prop alignment and local pose offsets.
- **Custom:** treat any other motion as a new rig-specific design, not a generic preset.

The tool interpolates authored poses; it does not generate motion capture, solve IK, infer grip constraints or guarantee realistic motion. Request missing rig details rather than inventing them. Keep asset publication separate.

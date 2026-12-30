# 08 • Make the action readable before adding polish

Animate only the states in scope. Match controller timing, event names and the project’s in-place or root-motion convention. Confirm which system moves the character through the world.

1. Block anticipation, action, contact and recovery as distinct poses. Scrub with a fixed chase camera. A player should be able to predict direction from the held anticipation.
2. For locomotion, mark contacts and passing poses. Match distance per cycle to speed × cycle duration. At 4 m/s a 0.5 s loop covers 2 m. Check feet against the floor while the controller moves. Test the seam across two loops. If the duration drifts, compare [first and last timestamps](notes/pipeline.md#two-reproducible-smoke-tests).
3. Lead with hips and chest. Delay ears, cloth, hair and tail tips by different amounts. Let a tail swing away from a turn and settle after the body. Check that the secondary motion leaves landing cues visible.
4. For faces, compare open, half-lid and closed states at play size. Use a stable texture region for a blink or a small deforming lid where profile matters. Drive texture or material swaps in Godot unless the pipeline explicitly carries them.
5. For a mechanism, animate its actual hinge or slider. Match contact, latch, collider, sound event if present and reset. Play forward, interrupt it, then trigger again.

**Pass** — Check first and last poses, fast turns, airborne transitions and the worst side angle. A short loop must wrap without an extra held frame. If a gesture disappears, adjust timing and silhouette before adding keys.

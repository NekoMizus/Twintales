# 03W • Build the playable space before the scenery

Use the real controller, collision and camera as soon as available. Keep the blockout cheap enough to move a whole ridge.

1. **Measure movement.** Test standing and running jumps at several rises and drops. Record reliable edge-to-edge gaps, run-up, stopping distance, headroom, slope and camera clearance. Test both heroes on shared routes. Mark proxy metrics provisional.
2. **Sketch the route.** Mark spawn, first goal, a landmark with a distinctive profile, alternate route, reward reveal, shortcut and recovery after a miss. Show the destination early. Hide the approach around a bend.
3. **Block masses.** Give each district a recognizable skyline, floor material and height. Leave quiet space behind pickups. Break corridors with bends and open a view at decisions. Use cheap collision from the first run.
4. **Play it both ways.** Try a slow entry, sprint, missed jump, return after unlocking a shortcut and a camera turn at each lip. Check that the hero’s body never hides the only depth cue.
5. **Split by visibility.** Group terrain and structures that appear together. Separate moving parts, reusable props, water and distant skyline. Put boundaries at stable seams. Test the vista, dense path and boss view before committing detail.

Estimate one view as visible terrain + sum of instance count × active triangles + effects geometry. Record surfaces, overlapping transparency and frame time separately. Compare the same camera before and after dressing. Set the scene target from the project’s frame-time goal and measurements.

**Check** — A playable loop still works with all decoration hidden. Preserve the measured gaps and landmarks when replacing proxies. See [worked orchard and visibility tests](notes/worlds.md) for a full level.

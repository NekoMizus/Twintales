# Building a world that is easy to read and cheap to draw

A world model has to support movement, orient the player and keep each view affordable. Work on those constraints together. The following orchard is a design exercise for Twintales. It does not set story, collectible or ability requirements.

## Measure the controller

Make a disposable test lane. Put a labelled floor grid beneath two platforms with adjustable height and separation. Use the gameplay camera, real collision and normal player controls. Record the controller version, chosen character, active ability state and input method.

| Test | Measure | Apply to the blockout |
| --- | --- | --- |
| Standing and running jumps | Reliable clear gap at level height and at several rises and drops | Size entry jumps for a comfortable approach. Measure the rise and gap together. |
| Sprint, brake and turn | Distance to stop and space to reverse | Leave clear landing depth before the next hazard. |
| Crest and doorway | Maximum walkable slope, step, overhead clearance, camera pull-in | Put a test arch and ridge beside the kit. |
| Failed jump | Recovery route and time to retry | Give a lower path a recognizable return point. |
| Shared route | Results for both heroes in the required states | Design shared jumps around the less capable state for that specific action. |

**Example only.** If a +0.5 m rise allows reliable gaps of 2.4 m and 2.1 m, a first shared gap of 1.6 m leaves the weaker result 0.5 m of horizontal margin. Try short run-ups, late camera turns and diagonal approaches. The test has to include the landing and the stop. A theoretical maximum does not capture any of those.

## Block a beginner orchard

1. **Entry meadow.** Keep the first turn broad and safe. Frame a distant wind-driven cider press between two tree groups. A rotating paddle gives the landmark a recognizable silhouette from either side.
2. **Fork.** Show both the easy low path along a dry channel and a shorter climb over broad terraces. Reveal one reward above the channel before the route to it is obvious. Let the path itself read with every pickup removed.
3. **Upper loop.** Bring the routes together at the press. The high overlook shows the starting gate, an optional shed behind a bank and the way back. Use a single strong diagonal in the tree line to point toward the shed.
4. **Recovery.** Put grass or a walkable bank below the early jumps. Falling should reveal a side route or put the player near a retry. Keep a deliberate challenge where the consequence is visible.
5. **Return.** Open a familiar gate from the other side. Check that its back face, shape and neighboring tree still identify it. On a revisit after collectibles disappear, the landmarks must carry navigation.

Try the same space with a high-speed turn, a low camera behind foliage, both tails and hair crossing the view, and the other heroine taking the fork in reverse. Ask where the player expects to go and what surface they expect to land on.

## Convert the blockout into a kit

Keep a locked copy of the playable surfaces. Define one grid interval, pivot convention and boundary cross-section. Make a straight bank, inside and outside bends, a height transition, a cap and one distinctive corner. Assemble them in several orders. Match edge positions, normals where the slope is continuous, UV scale and vertex colors. Test a rotated join and a moving camera along the seam.

Give a unique silhouette to destinations. Reuse ordinary path pieces, retaining walls and posts between them. Group repeated leaves into large cutout clusters. A near tree may need a modeled trunk and canopy masses. A distant tree can use a simplified crown or crossed cards if it holds up during an orbit. Preserve walkable lips, hazards and landmarks through every detail change.

### Variations worth testing

- **Snow and ice** — Separate snow banks from ice lanes through edge shape and value. Measure braking on the actual surface. Check a pale hero against the brightest ground.
- **Desert** — Use asymmetric ridge lines for orientation. Break long views with a dune saddle. Keep a near edge visible against haze and reserve shimmer for inactive ground.
- **Water** — Prototype entering, surfacing, turning below the surface and climbing out before modeling the basin. Mark exits with a silhouette visible from above and below. Test the camera crossing the surface. Separate the volume that triggers swimming from the visible plane. Check overlapping transparent water, bubbles and plants.

## Decide what can be hidden

Design a sightline break into the ridge, a gatehouse or an interior turn. A wall alone does not ensure renderer culling. Group geometry into plausible visibility regions, then inspect bounds. Godot can hide an occludee only when the relevant bounding box is fully occluded. An entire orchard merged into one mesh may stay eligible for rendering through a tiny opening. Splitting every fence plank instead adds work for object management and submission.

Use static occluders inside solid masses. Keep openings open. Check a moving gate with the occlusion debug view. Test instancing repeated props in spatial groups. Compare detail transitions while approaching and backing away. Fog can hide a transition visually. Actual distance culling or reduced detail must do the work.

### Worked camera estimate

These are hypothetical single-pass base meshes, excluding shadows, particles and interface elements. Count the instances that can be present together.

| Upper-loop view | Copies | Triangles each | Subtotal |
| --- | ---: | ---: | ---: |
| Visible terrain sections | 3 | 850 | 2,550 |
| Press and moving paddle | 1 | 480 | 480 |
| Playable hero | 1 | 900 | 900 |
| Enemies | 3 | 300 | 900 |
| Fruit pickups | 12 | 24 | 288 |
| Nearby trees | 6 | 120 | 720 |
| Distant crowns | 8 | 8 | 64 |
| **Estimated total** | | | **5,902** |

This is a comparison baseline. It proves no hardware frame rate. Moving the ridge to hide one 850-triangle section would reduce this estimate to 5,052 if the renderer actually rejects the section. A large translucent sheet may cost more pixel time than that section.

Measure the same camera path and scene state in a warmed-up build at the target resolution on the intended device. Record frame time, draw calls and rendered primitives, plus CPU and GPU time when available. Compare the high vista, dense path, close water view and busy encounter. Change one factor per comparison. If reducing resolution helps much more than reducing props, investigate fill, shader and overlap costs. If disabling many tiny objects helps most, inspect submission, materials and per-object updates.

## Evidence and further reading

- [Gregg Mayles on exploration and judging jumps in 3D](https://www.theringer.com/2018/06/19/video-games/banjo-kazooie-rare-mario-nintendo-98-video-games) and [the Banjo-Tooie team on interconnected areas](https://www.nintendolife.com/news/2021/01/feature_banjo-tooie_turns_20_-_the_rare_team_tells_the_story_of_bombs_bugs_and_bottles) explain the design intentions.
- [Mark Brown’s spatial analysis](https://gmtk.substack.com/p/the-world-design-of-banjo-kazooie) contrasts recognizable zones, central landmarks, shortcuts and the cost of confusing return travel.
- The Level Design Book covers [metrics](https://book.leveldesignbook.com/process/blockout/metrics), [wayfinding](https://book.leveldesignbook.com/process/blockout/wayfinding) and [modular kits](https://book.leveldesignbook.com/process/blockout/metrics/modular).
- Compare Nintendo’s [scene organization](https://ultra64.ca/files/documentation/online-manuals/man/pro-man/pro24/24-01.html) with Godot’s [occlusion culling](https://docs.godotengine.org/en/4.8/tutorials/3d/occlusion_culling.html), [mesh detail levels](https://docs.godotengine.org/en/4.8/tutorials/3d/mesh_lod.html) and [3D optimization](https://docs.godotengine.org/en/4.8/tutorials/performance/optimizing_3d_performance.html).

# 09 • Match the visible promise to the playable surface

Decide what should block movement, trigger an event, stop the camera or merely decorate. Keep these responsibilities distinct. Preserve existing collision layers and masks.

| Case | First choice | Check |
| --- | --- | --- |
| Hero or enemy | Existing movement capsule or simple convex body | Can turn and brush a wall without catching ears, hair or tails |
| Pickup or damage window | Separate overlap area | Entry, exit and repeat match the intended interaction |
| Moving platform or lever | Primitive or small convex set attached to the moving body | Rider follows through the full stroke |
| Static ground or cave | Simplified static trimesh where primitives would lose the route | Stable normals, walkable slopes and consistent rim |
| Rail, foliage or trim | Block only the portion that conveys a real obstacle | Camera and player pass as promised |

Test with visible collision in Godot. Put a standing player on a seam, run diagonally along it, jump toward each corner, step off the lip and rotate the camera while touching a wall. On a modular kit, test after rotation and on both sides of a chunk boundary. Keep the walkable shape stable across visual detail levels.

**Pass** — No invisible curb, false floor, missing back wall or phantom landing. If a player repeatedly misses a fair-looking jump, compare visible lip, actual collision and controller metrics before changing the art. Mark gameplay tests pending if the controller is unavailable.

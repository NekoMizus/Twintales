# 10 • Export a clean scene and inspect the import

Prefer the existing working pipeline. Otherwise keep an editable `.blend` with its texture sources and export a `.glb` for Godot. Keep the source outside the import tree if both would be imported. Save reusable import settings.

1. Confirm units and pivot against the scene anchor. With standard glTF axes, Blender +Z is up and −Y is the model’s front. In Godot these become +Y and +Z. The camera looks down local −Z. Preserve any intentional controller offset.
2. Export only the approved hierarchy, meshes, required bones, sockets and clips. Exclude reference objects, helpers, unused variants, lighting rigs and cameras. Start from the agreed rest pose. Check modifier results and triangulation without applying destructive changes to the editable rig.
3. Verify texture paths or embedding, UVs, normals, color attributes, alpha mode, material assignments, clip ranges and names. Bake unsupported controls. Recreate any engine-specific shader behavior in Godot.
4. Reimport and inspect the actual instance. Keep authored gameplay, collision and material overrides in a wrapper or inherited scene so reimport preserves them. Reimport once more after integration.

If the project root contains `project.godot`, an editor build can check imports from that directory.

```sh
godot --headless --path . --import
```

**Pass** — Inspect errors, then check scale, orientation, ground contact, surface and triangle counts, face swaps, loops and vertex color in engine. A clean headless import only confirms the import step. For discrepancies, compare source → GLB → imported instance to locate the first change. See [pipeline notes](notes/pipeline.md).

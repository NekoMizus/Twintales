# Blender → glTF → Godot field notes

Use these checks when a model changes on the way into the game. Verify the project’s actual settings. Importer behavior can change with version, preset and asset.

## Trace one discrepancy

| Symptom | Compare first | Smallest likely correction |
| --- | --- | --- |
| Tiny, huge or facing backward | A known metre, a forward marker and parent transforms in each stage | Correct one conversion or one intentional controller offset. Recheck sockets. |
| Same triangles, many more vertices | UV discontinuities, split normals and material primitives | Keep visible seams and hard breaks. Eliminate accidental cuts and unused attributes. |
| Ground colors vanished | Blender color attribute, glTF `COLOR_0` and final material | Check export selection, vertex color as albedo and any material override. |
| Coverage holes at distance | Alpha threshold, mip levels and neighboring atlas pixels | Preserve cutout coverage, dilate edge color and check the smallest useful mip. |
| Face frame missing | Static GLB appearance versus runtime state driver | Reconnect the material or UV switch and preview all states. |
| Arm deforms only at distance | Bind pose, imported weights and generated detail levels | Test with automatic mesh LOD disabled on the suspect mesh alone. |
| Loop pauses or drifts | First and last key times, duration, motion ownership and loop flag | Remove an unintended time offset or extra hold. Check two consecutive loops. |
| Collider or script vanishes after reimport | Generated scene versus authored wrapper and node paths | Restore stable names and keep reusable behavior outside generated content. |

## Count the same thing twice

**Source.** Inspect the post-modifier render mesh in the intended state. In Blender, count loop triangles on the evaluated mesh. Check hidden variants, linked instances, pose changes and export filters. A quad usually becomes two triangles.

**GLB.** For a triangle-list primitive, divide the index accessor count by three. If unindexed, use the position accessor count instead. For a strip or fan with n entries, n−2 is the number of candidate triangles, including any degenerates. Do not apply that rule to lines or points. Sum each mesh once for asset storage and each active node instance for a scene estimate. A vertex may split where a normal, UV or other attribute changes.

**Godot.** Inspect mesh surfaces and the actual level of detail. Distinguish the stored mesh, copies visible to the camera and work submitted across passes. A material slot, glTF primitive, Godot surface and draw call are different measurements. Profile the final scene.

## Two reproducible smoke tests

These observations used Blender 4.3.2, uncompressed GLB with Y-up conversion and a headless Godot 4.8 stable editor. They verify a small transfer path. No Twintales project scene or N64 executable was used.

1. Create a one-metre cube with the origin centred on its bottom, flat face normals, default UVs and a corner color attribute connected to Base Color. Add a forward marker at Blender (0, −0.65, 0.5). Export, import and instantiate. The imported box extended from Y = 0 to 1. The marker became (0, 0.5, 0.65). The mesh had one surface, 24 render vertices, 36 indices and vertex color enabled as albedo. Its eight original positions still described 12 triangles.
2. Bind five six-sided rings plus end caps to two connected bones, blending the centre ring equally. Rotate the tip out and back at 24 fps. With keys at 1, 13 and 25 and the default time offset preserved, the GLB ranged from 1/24 to 25/24 s. Godot reported 1.04167 s. Keys at 0, 12 and 24 with the range moved to match produced 0–1 s, two bones, two binds and 56 triangles. For a one-second cycle, check the received duration and first key. An exporter that already shifts time to zero needs no extra adjustment.

## Direct documentation

- Blender covers [seams](https://docs.blender.org/manual/en/5.3/modeling/meshes/uv/unwrapping/seams.html), [weight tools](https://docs.blender.org/manual/en/4.4/sculpt_paint/weight_paint/editing.html) and [glTF export](https://docs.blender.org/manual/en/4.3/addons/import_export/scene_gltf2.html). The conceptual pages span manual versions. Check the installed exporter for option names.
- Khronos defines [glTF 2.0](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html), including primitive modes, attributes, skins and animation accessors.
- Godot 4.8 covers [model orientation and rest pose](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_3d_scenes/model_export_considerations.html), [advanced import settings](https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_3d_scenes/advanced_import_settings.html) and [command-line import](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html).
- For runtime issues consult [StandardMaterial3D](https://docs.godotengine.org/en/4.8/tutorials/3d/standard_material_3d.html), [collision shapes](https://docs.godotengine.org/en/4.8/tutorials/physics/collision_shapes_3d.html) and [mesh LOD](https://docs.godotengine.org/en/4.8/tutorials/3d/mesh_lod.html).

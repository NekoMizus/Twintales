"""Rebake a pickup sprite and export its billboard from the project root.

blender -b art/Apple.blend --python-exit-code 1 -P tools/export_apple.py
blender -b art/Heart.blend --python-exit-code 1 -P tools/export_apple.py
blender -b art/Coin.blend --python-exit-code 1 -P tools/export_apple.py
blender -b art/Bell.blend --python-exit-code 1 -P tools/export_apple.py
blender -b art/Talisman.blend --python-exit-code 1 -P tools/export_apple.py
"""
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy

asset = Path(bpy.data.filepath).stem
if asset not in {"Apple", "Heart", "Bell", "Coin", "Talisman"}:
    raise ValueError(f"No billboard export configured for {asset}")
output = Path(__file__).resolve().parents[1] / "game" / asset.lower()
source = bpy.data.scenes["Turntable"]
billboard = bpy.data.scenes["Billboard"]
card = billboard.objects["Card"]


def bake_turn(filename: str) -> None:
    """Pack Blender's bottom-up pixels into four rows, frame one at top left."""
    bpy.context.window.scene = source
    size = 64
    columns = 4
    width = columns * size
    pixels = [0.0] * (width * width * 4)
    with TemporaryDirectory() as folder:
        for index in range(columns * columns):
            source.frame_set(index + 1)
            source.render.filepath = str(Path(folder) / f"{index}.png")
            bpy.ops.render.render(scene=source.name, write_still=True)
            image = bpy.data.images.load(source.render.filepath)
            if tuple(image.size) != (size, size):
                raise ValueError("Render each sprite at 64 × 64 pixels")
            frame = image.pixels[:]
            bpy.data.images.remove(image)
            if index == 0:
                first_frame = frame
            elif index == 8 and frame == first_frame:
                raise ValueError("Identical frames after half a turn. Check Turntable playback.")
            x = (index % columns) * size
            y = (columns - 1 - index // columns) * size
            for row in range(size):
                start = 4 * ((y + row) * width + x)
                offset = 4 * row * size
                pixels[start:start + 4 * size] = frame[offset:offset + 4 * size]

    atlas = bpy.data.images.new("Bake", width, width, alpha=True)
    atlas.pixels[:] = pixels
    atlas.filepath_raw = str(output / filename)
    atlas.file_format = "PNG"
    atlas.save()
    bpy.data.images.remove(atlas)


output.mkdir(exist_ok=True)
if asset in {"Bell", "Coin"}:
    # Both finishes are painted on the same turning shell.
    finish = bpy.data.materials["Burnished metal"].node_tree.nodes["Finish"]
    for metal in ("Silver", "Gold"):
        finish.layer_name = metal
        bake_turn(f"{metal}.png")
elif asset == "Talisman":
    for element in ("Fire", "Water"):
        for paper in source.collection.children:
            paper.hide_render = paper.name != element
        bake_turn(f"{element}.png")
    seal = bpy.data.scenes["Zodiac Seal"]
    bpy.context.window.scene = seal
    seal.render.filepath = str(output / "Seal.png")
    bpy.ops.render.render(scene=seal.name, write_still=True)
else:
    bake_turn("Turn.png")
# The camera constraint and animated UV material are preview-only.
# Godot applies the equivalent camera transform and frame selection in a shader.
bpy.context.window.scene = billboard
card.constraints.clear()
bpy.ops.object.select_all(action="DESELECT")
card.select_set(True)
bpy.context.view_layer.objects.active = card
bpy.ops.export_scene.gltf(
    filepath=str(output / f"{asset}.glb"),
    export_format="GLB",
    use_selection=True,
    use_active_scene=True,
    export_materials="NONE",
    export_animations=False,
)

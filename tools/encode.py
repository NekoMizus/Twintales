"""Frame the native Godot capture at 4x and add shot and live clip labels."""
from pathlib import Path
import json
import subprocess
import sys


def font(name):
    return subprocess.check_output(["fc-match", "-f", "%{file}", name], text=True)


def encode(folder):
    frames = len(list(folder.glob("[0-9][0-9][0-9][0-9].png")))
    cuts = json.loads((folder/"edit.json").read_text(encoding="utf-8"))
    titles = [row for i, row in enumerate(cuts) if i == 0 or row[1] != cuts[i-1][1]]
    if len(titles) != 10 or frames <= cuts[-1][0]:
        raise ValueError("Expected all ten shots in a fresh frame directory")
    ink, cream, coral, mint = "352140", "fff9ee", "fc6641", "7ce3c0"
    mono = font("Noto Sans Mono:style=Bold")
    bold = font("Noto Sans:style=Black")
    italic = font("Noto Sans:style=Black Italic")
    layers = ["scale=1280:960:flags=neighbor", "format=gbrp",
              f"pad=1280:1104:0:84:0x{cream}", f"drawbox=0:1044:1280:60:0x{ink}:t=fill"]

    def label(txt, x, y, size, color, face, start=0, end=frames):
        layers.append(f"drawtext=fontfile='{face}':text='{txt}':fontsize={size}:"
                      f"fontcolor=0x{color}:x={x}:y={y}:y_align=baseline:"
                      f"enable='between(n,{start},{end-1})'")

    label("Pip", 32, 58, 54, ink, italic)
    label("•", 126, 67, 65, coral, bold)
    label("TWINTALES   /   V8", "w-tw-32", 52, 24, "685579", mono)
    label("GODOT 4.8   /   320 × 240   /   1×", "w-tw-32", 1083, 22, cream, mono)
    for row, following in zip(titles, titles[1:]+[[frames]], strict=True):
        start, n, title, view, _ = row
        label(title, 176, 56, 36, ink, bold, start, following[0])
        label(f"{n:02}  /  {view.upper()}", 32, 1083, 23, mint, mono, start, following[0])
    for row, following in zip(cuts, cuts[1:]+[[frames]], strict=True):
        label(row[-1], 345, 1083, 23, cream, mono, row[0], following[0])
    output = Path(__file__).resolve().parent.parent/"Pip-v8-reel.mp4"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", "60", "-i", str(folder/"%04d.png"),
                    "-vf", ",".join(layers), "-an", "-c:v", "libx264", "-crf", "15", "-preset", "fast",
                    "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(output)], check=True)


if __name__ == "__main__":
    encode(Path(sys.argv[1]))

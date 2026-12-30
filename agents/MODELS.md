# Twintales • 3D modeling

Use this guide to create, edit or review original characters, props and playable environments in Blender for Godot 4.8. For a repair, open the step that owns the defect and check only what it affects. For a new asset, follow one row in order. Open each file when you reach it. Paths under `.ai/ref/style/` are read-only studies.

| Asset | Steps |
| --- | --- |
| Hero, NPC, enemy, boss | 01 → 02 → 03C → 04–06 → 07–08 if animated → 09–11 |
| Pickup, switch, scenery, mechanism | 01 → 02 → 03P → 04–06 → 07 if skinned → 08 if moving → 09–11 |
| Terrain, building, room, whole world | 01 → 02 → 03W → 04–06 → 09–11. Give moving parts the prop route. |

## Art direction

Aim for the chunky silhouettes, painted volume and comic timing of Rare’s Banjo-Kazooie and Donkey Kong 64. Give the form one exaggerated feature players can name from behind. Push the pose, cut clear gaps between limbs and put light into the paint. Let a few large shapes do the acting. Model the turn of a muzzle, paint its soft cheek, animate a skeptical blink. A lever can look impatient through its lean alone. A hillside should show where to jump before the grass is painted.

## Working limits

These are **Twintales starting points** for one visible state after triangulation. Preserve approved briefs and measured performance. Spend extra triangles where they change silhouette, bending or play.

| Role | Starting triangles |
| --- | ---: |
| Playable hero including active accessories | 800–1,000 |
| Common enemy or speaking NPC | 200–550 |
| Featured boss | 700–1,500 |
| Repeated pickup or small dressing | 12–80 |
| Interactive prop or scenic module | 60–300 |
| World | Budget the busiest camera view in 03W |

Start with 16–64 texel motifs, one opaque surface where practical and a second for a distinct rendering need. A larger atlas can hold many motifs. The N64 held 4 KiB of active texture data. A 32 × 32 RGBA16 patch takes half. Standard F3DEX used a 32-vertex cache that could be refilled many times. Frame cost depends on the whole view. The target here is the look in Godot. A hardware build needs its own renderer and measurements.

## Step files

- [01 Brief and scale](agents/01-brief.md) · [02 Choose evidence](agents/02-references.md)
- [03C Character](agents/03-character.md) · [03P Prop](agents/03-prop.md) · [03W World](agents/03-world.md)
- [04 Topology](agents/04-topology.md) · [05 UV layout](agents/05-uv.md) · [06 Paint and shading](agents/06-paint.md)
- [07 Rig and weights](agents/07-rig.md) · [08 Motion and expressions](agents/08-motion.md)
- [09 Collision](agents/09-collision.md) · [10 Export and import](agents/10-export.md) · [11 Review](agents/11-review.md)

At each check, fix the earliest cause and continue within scope. Keep one short record of decisions and evidence. Flag any untested behavior.

## Look up only when needed

[Measured references](agents/notes/reference-index.md) · [Rare art direction](agents/notes/rare.md) · [N64 limits](agents/notes/n64.md) · [World design](agents/notes/worlds.md) · [Pipeline sources](agents/notes/pipeline.md) · [Using this guide with Codex](agents/notes/workflow.md)

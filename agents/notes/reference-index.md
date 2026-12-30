# What the reference models actually contain

Read one row for an art decision. The files are studies from The Models Resource in `.ai/ref/style/`. The package contains measurements only. This snapshot covers ten supplied DK64 archives. The five other models in the reported library were unavailable for measurement. The [Banjo evidence](rare.md) comes from interviews and technical studies.

## Character comparisons

| Study | OBJ positions | Raw triangles | Index triples | Blender triangles | Materials / maps | What to inspect |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Diddy Kong | 345 | 678 | 678 | 678 | 1 / 1 | The projecting brim and long rear sweep show heading in profile. |
| Donkey Kong | 450 | 704 | 702 | 702 | 1 / 1 | Shoulder slope, knuckle contact and a muzzle that clears the chest. |
| Lanky Kong | 355 | 1,422 | 703 | 703 | 1 / 1 | Extreme reach against a short lower body. Check duplicate faces. |
| Chunky Kong | 359 | 717 | 707 | 707 | 1 / 1 | Broad upper body with one large patterned panel visible from behind. |
| Tiny Kong | 385 | 766 | 762 | 762 | 1 / 1 | Sideways hair tapers dominate the rear outline and almost vanish in profile. |
| Gnawty | 141 | 266 | 260 | 260 | 2 / 2 | A single belly patch, two bright teeth as one graphic and a paddle-shaped tail. |
| Beetle | 214 | 390 | 390 | 390 | 7 / 7 | A few shell facets carry painted bands. Check the rear against the profile. |
| Owl | 255 | 430 | 428 | 428 | 86 / 15 | Bright facial disc and feather groups. Compare texture variety with material count. |
| Llama | 249 | 472 | 472 | 472 | 9 / 9 | Narrow chest, long neck and a light-to-dark transition along the body. |
| Armydillo | 510 | 830 | 830 | 830 | 21 / 21 | Threat direction comes from projecting parts. Texture supplies the metal seams. |

### What the columns mean

- **Positions** is the number of `v` lines. **Raw triangles** is the face count in each triangulated OBJ. **Index triples** counts distinct sorted triples of position indices, ignoring winding, UVs, normals and material. This comparison can collapse intentional backfaces and layers. It also misses coincident faces that use different indices.
- **Blender** is an independent import measurement in 4.3.2 with OBJ object and group splitting disabled. Each imported face was triangular. Different importer settings can produce other counts. No column reconstructs an original display list or proves an in-game detail level.
- **Materials / maps** counts distinct `usemtl` names assigned to faces and distinct `map_Kd` image paths those materials reference. The Owl has three used materials without a diffuse map. The Llama has one additional PNG and Armydillo has two preview renders outside the used maps. Never price an asset from the number of files in the folder.

### Calibration

The five playable imports span **678–762 triangles**, with a median of **703**. The 800–1,000 working range in [the guide](../../MODELS.md) leaves room for animated accessories. A new hero can finish below it. The NPC and enemy examples cover four subjects. One boss gives a point of comparison. Prop and world targets need independent scene tests.

Lanky has 695 index triples recorded twice and eight recorded four times. That accounts for all 1,422 faces. In contrast, six pairs on Gnawty and two on Owl include reversed winding. Inspect both sides of a suspect surface and compare its material before deciding whether it is redundant. Do this on the working asset, leaving the study untouched.

### Texture evidence

The five playable sheets measure 224 × 96 (Diddy), 352 × 64 (Donkey), 160 × 224 (Lanky), 417 × 128 (Chunky) and 192 × 96 (Tiny). They contain reusable swatches, gradients and feature art. Those dimensions describe export packing. They do not establish native texture loads.

For Diddy, map the mean UV of each triangle to the PNG and partition it into 32 × 32 cells from the top left. The zero-based cells (5,0) and (5,1) contain 235 and 332 face centres. That is **567 of 678**, about 84%. This measures reuse by face count only. A triangle can span cells and cover any number of screen pixels. Try a reusable light roll on an original sleeve or tail before painting a whole unique unwrap.

Across the other five DK64 models, 31 of the 54 referenced maps are 32 × 32. Armydillo includes two 24 × 24 patches. Its readme advises clamping maps 6, 19 and 20. Check eye and trim edges before interpreting smears as intentional painting.

## Recount

Run [the read-only counter](../tools/ref_stats.py) with Python 3.10+ from the project root. It reads plain OBJ files and OBJ members inside ZIPs. It writes only to the terminal.

```sh
python3 .ai/agents/tools/ref_stats.py .ai/ref/style
python3 .ai/agents/tools/ref_stats.py .ai/ref/style --match lanky
```

The columns are position records, faces, triangle equivalents, unique triples, used material names and path. The counter estimates a simple polygon of n corners as n−2 triangles. A dash marks a mixed or untriangulated file. It does not follow material paths, parse rig data or deduplicate copies between archives and extracted folders. Select one copy per model. Read the MTL and linked images separately when needed.

The helper targets small references. It skips oversized inputs and reports a partial run with a nonzero exit. Other formats require their original importer. For a new reference, note the game, role, active variant, raw and imported counts, used images and one observation that changes a modeling decision.

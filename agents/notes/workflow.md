# Using the guides with Codex

## Install once

Merge the archive into the project root so the entry point is `.ai/MODELS.md` and the linked files are in `.ai/agents/`. Keep the existing reference folder intact. The archive does not supply or replace `AGENTS.md`. If a guide filename already exists, compare it before merging.

For on-demand use, mention `.ai/MODELS.md` in the modeling task. For automatic discovery, add this single line to the existing repository-root `AGENTS.md` or an equivalent instruction file that already loads.

> For 3D asset work, read `.ai/MODELS.md` once and follow only the applicable steps. Open research notes when a decision needs evidence.

Codex normally discovers instructions along the path from the project root to the current working directory. A custom filename or a file in a sibling directory needs an explicit reference or configured discovery. Keep the detailed art guide outside the always-loaded instructions.

## Spend context on decisions

| Request | Read | Inspect |
| --- | --- | --- |
| Check the fox’s rear silhouette | Entry point + [03C](../03-character.md) | One black chase view and the worst side pose |
| Fix a stripe bleeding onto the shoe | [05](../05-uv.md), then [10](../10-export.md) if the runtime asset changes | One problematic mip and one corrected import |
| Fix a held blink | [08](../08-motion.md) and the relevant [transfer check](pipeline.md#two-reproducible-smoke-tests) | Eye state names and first/last timestamps |
| Repair an invisible curb | [09](../09-collision.md) | Collision overlay and one diagonal crossing |
| Restore performance at the orchard overlook | [03W](../03-world.md) and [the worked estimate](worlds.md#worked-camera-estimate) | The same view before and after one change |

Choose the earliest failing stage. A texture fix rarely needs the skeleton history. On a new character, proceed through all applicable stages. Finish each check before changing the next dependency. Reading files later does not erase earlier context. The savings come from skipping irrelevant files, avoiding repeated reads and replacing long dumps with pertinent measurements.

### Small handoff

For a resumed job use one record like this illustrative example. Carry forward decisions and open risks. Leave logs, meshes and reference sheets at their paths.

```text
Orchard press | moving prop | pivot at left pin
156 active tris | 1 opaque surface | pad separates in profile
Fault | handle clips post at full travel
Next | shorten stop, replay latch and reset in engine
```

No extra progress file is needed for a small edit. For large work, update existing notes only when a decision or test result changes. Show one comparison at gameplay size. Enlarge just the failed area.

## Maintain the split

One step should own one decision, one small sequence of actions and a visible or measurable check. Move rationale and citations into a note when several steps would repeat them. Add an example when it resolves a real failure. Remove a rule if it produces no improvement or duplicates the brief.

### Measured reading cost

These counts use `o200k_base` with `js-tiktoken` 1.0.21 on each UTF-8 Markdown file, then add the results. They exclude optional research, code, images, tool messages and task input. A production model may use another encoding.

| Scope | Approximate tokens |
| --- | ---: |
| Entry point only | 834 |
| Entry point plus one step | 1,135–1,206 |
| New static prop, including all common steps | 3,825 |
| New animated character, including all common steps | 4,528 |
| Entry point plus every production step | 5,219 |

To compare a single model, retrieve its line from the index. For example, run this from the repository root.

```sh
grep -F '| Tiny Kong |' .ai/agents/notes/reference-index.md
```

Columns after the name give OBJ positions, raw triangles, distinct position-index triples, imported triangles, materials / maps and a visual cue. Read the counting method if those columns disagree.

When changing the instructions, replay a hero, a prop, a room and a narrow repair. Keep their briefs, source assets and cameras fixed. Compare the number of accepted checks, specific visual defects, repeated reads, revisions and final input/output tokens when available. Spend additional context when it measurably improves the result.

## Sources

See OpenAI’s [Codex instruction discovery guide](https://developers.openai.com/codex/guides/agents-md/), [best practices](https://developers.openai.com/codex/learn/best-practices/) and [guidance on concise instructions and progressive disclosure](https://developers.openai.com/blog/rethinking-skills-and-prompts-for-gpt-6-astra). The examples and file organization here are specific to Twintales.

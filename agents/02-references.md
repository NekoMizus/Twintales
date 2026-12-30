# 02 • Choose the evidence that answers the question

Use the brief for identity. Use `.ai/ref/style/` at the project root for construction and visual comparisons. Use the matching row of the [measured index](notes/reference-index.md). Pick one reference for the problem and a second only if it answers a different question.

1. Name a question. “What survives behind the head when the camera turns?” is more useful than “How does Rare look?”
2. Inspect the relevant view at equal on-screen height. Compare silhouette, unlit color, then wireframe as needed. Observe how much of a feature comes from the outline, texture, vertex color or pose. A static OBJ alone cannot prove animation, lighting or original render state.
3. Record one observation and one original decision. Example — “Hair reads as a broad taper. Give the fox a single swept wedge with a gap above the shoulder.” Keep the reference out of scene dependencies and exports.

If the index is sufficient, skip file inspection. If it is stale, run this from the project root for a targeted count.

```sh
python3 .ai/agents/tools/ref_stats.py .ai/ref/style --match tiny
```

Omit `--match tiny` for the full OBJ inventory. [Counter details](notes/reference-index.md#recount) explain its limits. Without local files, use the documented observations and label any new estimates.

**Check** — State what you will change in the blockout and which view could disprove that choice. Keep raw dumps and reference images out of the handoff.

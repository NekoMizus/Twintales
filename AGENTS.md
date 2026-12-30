# Twintales

Twintales is a 3D collectathon platformer built in Godot 4.8 with editable Blender assets. Its primary influence is Rare’s Donkey Kong 64, with Banjo-Kazooie informing the world design and character humor. The Nintendo 64 is the reference point for art direction and controller layout.

## Design priorities

- Give the fox and cat distinct silhouettes, movement and personalities. Players should recognize either heroine from behind at gameplay distance.
- Build worlds around recognizable landmarks, connected routes and rewarding detours. Preserve enough visual cues to navigate after the collectibles are gone.
- Make landing edges, hazards and interactive objects readable from the gameplay camera. Check that the camera still shows the next landing during a jump.
- When changing controls, preserve the existing bindings and check that the action fits the N64 controller layout.

## 3D modeling

For character, prop or environment work, follow `agents/MODELS.md`.

- Read only the steps needed for the current task. Consult research notes when they answer a specific question.
- Use the approved design sheet for identity and proportions. Study `.ai/ref/style/` for construction techniques. Keep those references out of game assets and exports.
- Respect the requested production stage. A blockout ends with a reviewed silhouette and proportions. Leave final topology, textures and rigging for their own stages.

## Verification

Follow the conventions of the nearest working asset or scene. Keep changes focused and preserve unrelated work. Run checks relevant to the change. Inspect visual work at gameplay scale and test gameplay changes in the affected scene. Report what changed, what you verified and what remains untested.

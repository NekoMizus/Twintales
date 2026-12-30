# 07 • Rig for the poses that matter

Use for deforming meshes. A hinged prop can go straight to [motion](08-motion.md). Match any existing skeleton, rest pose, bone names and attachment points.

1. Confirm scale, forward direction, anatomical left and right, and clean transforms before binding. Place a stable root at the agreed origin with a separate pelvis for body weight. Align pivot centres to shoulders, elbows, knees, ankles and jaw. Check local axes and mirrored bone roll.
2. Bind rigid accessories to their moving parent. For flexible skin start with one dominant influence per region, then blend across bends. Remove stray weights, normalize deform groups and inspect every unweighted vertex. Prefer one or two influences where they hold up. Verify the export limit for the actual pipeline.
3. Give hair, ears and each active tail independent roots. If the brief specifies five bones per tail, distribute their pivots along the curve, with more control where curvature changes. Keep the base anchored to the pelvis. Check each supported tail configuration for gaps or dangling attachments.
4. Pose a deep squat, knee lift, full arm swing, head turn and maximum appendage sweep. Inspect a rear view for crossed arcs, then orbit the joint. Fix pivot placement first, weights second and missing geometry third.

**Pass** — Feet stay level, limb volume holds, the face turns with the skull and no unrelated part moves when a single bone rotates. Restore rest pose and verify that export includes required attachment ancestors. Bake control constraints to the delivered deformation rig when needed.

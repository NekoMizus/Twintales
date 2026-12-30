# 04 • Turn the blockout into an economical mesh

Keep an editable source. Preview the evaluated mesh with the same modifiers and triangulation the export will use. Count triangles by active state, including clothing, hair and attachments.

1. Work around the outline in profile, front and chase views. Place rings at changes of width, direction, material boundary or bend. Slide vertices until the outline flows. Remove a ring if the projected curve, color gradient and deformation survive without it.
2. Taper limbs and pinch at joints. Put a ring on either side of a hard bend and add support on the outside only when a test pose collapses. Overlap rigid parts under cuffs or armor. Weld continuous skin where a gap would open.
3. Use smooth normals across rounded masses and hard breaks at lips, manufactured corners or intentional creases. Keep useful long flat spans. Split twisted quads along the diagonal that holds the form in motion. Pin important diagonals before baking.
4. Inspect backface culling, repeated faces, zero-area triangles, stray vertices, coplanar layers and accidental interior shells. Preserve deliberate open borders, mirrored seams and two-sided cutouts. Align the vertices along both sides of modular boundaries to prevent cracks.

**Cost check** — Joining two rings of six vertices costs 12 side triangles. Two extra rings on four such tails cost 96 before caps. Spend those faces only where the bend shows.

**Pass** — Compare silhouette and extreme pose before and after every major reduction. If over budget, remove unseen surfaces, shallow trim and straight intermediate rings first. Record the evaluated count and unresolved deformation risk.

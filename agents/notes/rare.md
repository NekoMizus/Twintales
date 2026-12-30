# How to get the Rareware look

The useful question for Twintales is **where does the viewer get the impression of volume, character and purpose?** Look separately at the contour, the color on the surface and the motion. A perfectly smooth grey mesh can lose most of the appeal when reduced to a small character on screen.

## What the artists described

| Evidence | Practical implication |
| --- | --- |
| [Steve Mayles on Banjo-Kazooie](https://www.nintendolife.com/news/2018/12/feature_20_years_after_the_release_of_banjo-kazooie_we_speak_to_the_guys_who_made_it) describes breaking large images into pieces and transferring lighting from more detailed renders to game models. He also recalls frame-rate pressure from a large, animated, interactive character. | Put the visible relief in a small patch when the outline stays unchanged. Test a moving set piece as part of its entire room. |
| [An archived Rare artist profile](https://www.raregamer.co.uk/rare-life-an-interview-with-a-rare-artist/) describes a DK64 artist using texture repetition and polygon shading to suggest roundness. | Curve the shading over a few purposeful planes. Try a painted roll of light before adding radial segments. |
| [Mark Stevenson on DK64](https://www.nintendolife.com/news/2019/11/feature_donkey_kong_64_devs_on_bugs_boxing_and_20_years_of_the_dk_rap) explains how the team rebuilt older surface models as polygons, rendered mouth detail into textures and reworked animation to survive several viewpoints. | Treat a polished illustration as a design reference. Build around the camera, joints and pose. Give the inside of a mouth a tiny painted gradient if its profile is already convincing. |
| [Steve Mayles on character briefs](https://miketendo64.com/2022/01/20/interview-steve-mayles-bk-nso-ep/) recalls compact descriptions that gave the artists space to invent. [Gregg Mayles on humor and exploration](https://www.theringer.com/2018/06/19/video-games/banjo-kazooie-rare-mario-nintendo-98-video-games) describes deliberately awkward personalities and approachable jumps. | Give each actor a job and a comic flaw. Give the player enough space to observe the joke and still judge the route. |

These sources document techniques and intentions. The recipes below are Twintales interpretations. Different Rare teams and individual levels varied.

## Two useful lenses

**Banjo-Kazooie** — Look at how the world takes part in the joke. A building or tool can act like a resident. Broadly recognizable destinations give exploration a structure. Vertex color and transitions let a patch of earth belong to a particular place. For Twintales, a sagging orchard scale could wince as the basket fills. Keep the scale readable even with the eyes closed.

**Donkey Kong 64** — Look at the cast as a lineup. In the [supplied exports](reference-index.md), a long arm span, weight over the knuckles, an oversized hair sweep or a projecting tail changes the outline from across a room. Clothing makes broad blocks of color. Small gradients and localized features then explain the curved forms. At the same on-screen height, each heroine should have an equally strong distinction.

## Decide what to model, paint and move

| Feature | Put into geometry | Put into paint or motion |
| --- | --- | --- |
| Face | Muzzle projection, brow shelf, ears and enough cheek to turn the head | Eye whites, iris, lid, mouth interior and expression changes |
| Outfit | Jacket hem where it flares, shoe toe, silhouette of a clasp | Seams, pockets, sole stripe and a soft shadow under the hem |
| Fur or hair | A few tapered locks, different root directions, clear tip shapes | Color breaks, soft glints, compressed shadow at a tie and delayed motion |
| Timber and metal | Uneven support, contact bevel, bent handle or protruding ring | Grain, rivets, painted rim, dark underside and wear at the grip |
| Terrain | Crest, ledge lip, path bend and occluding bank | Warm-to-cool shifts, path blend, moss band and broad grounding shadow |

### A practical shading experiment

Take one six-sided tapered sleeve. Paint a small swatch with a light centre that rolls into a darker edge. Map the front of the sleeve across the roll and the inner arm toward the shade. Reserve a separate strip for the cuff. Compare flat fill, painted swatch and painted swatch with soft directional light. Rotate the pose through 180°. If a highlight stays glued to the wrong face, paint the local curvature more softly and let the scene light provide direction. Keep the cheapest version that survives both angles.

### A practical expression experiment

Test one head with open eyes, lowered lids and a side glance. Keep the pupil anchored to the surface as the head rotates. Use a texture change for an expression within the outline. Use geometry when a lid, jaw or cheek moves the outline. A floating card that looks plausible head-on can detach at three-quarter view. The [community geometry notes](https://hack64.net/wiki/doku.php?id=banjo_kazooie%3Ageometry_layouts) describe part selection for blinking in Banjo-Kazooie. Other faces can use different methods.

### A practical terrain experiment

Start with a quiet grass tile and an earth tile on a bent strip. Put a broad cool value under the bank and warmer color at the crest. Vary the path width with vertex alpha driving a texture mix. Compare the ground with and without its colors from the entry camera. [Alfred Baudisch’s breakdown](https://alfredbaudisch.com/experiment-logs/banjo-kazooie-n64-environments-and-levels-texture-blending-and-vertex-color-usage/) and [a second visual comparison](https://kbrecordzz.com/2022/12/17/banjokazooie/) show how much form and path information these channels can carry.

## When the result feels generic

- **Toy made of spheres** — Change the mass distribution and taper. Join or overlap at an anatomical landmark. Make the profile carry the expression.
- **Flat colored facets** — Smooth the intended continuous region and paint a value roll. Keep a deliberate break under the shoe or lip.
- **Busy but lifeless** — Remove the smallest marks. Stage one readable reaction, such as a confident lean followed by a nervous ear flick.
- **Every object is shouting** — Let the interactable own the clearest outline, highest local contrast or single moving accent. Group background values.
- **Retro filter doing all the work** — Disable effects and inspect the chase view. Rework the outline, big color masses or posture that disappeared.

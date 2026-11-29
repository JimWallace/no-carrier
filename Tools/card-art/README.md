# Card art (beta)

The Godot frontend shows a picture on every contract and breach card
(`docs/design/decisions.md`, "Card art"). The picture is a greyscale PNG in
`godot/project/art/cards/<card-id>.png` (the contract deck) or
`godot/project/art/breach/<card-id>.png` (the breach deck; a breach card
with none there uses the contract picture of the same id). The shader
`godot/project/shaders/card_art.gdshader` turns it green, adds scanlines
and glow, and decrypts it with glyph rain when the card arrives in hand.

Any greyscale image works: a photo, a painting, a render. The beta art is a
set of small 3D scenes, one per card, written as signed-distance functions
in `scenes.glsl` and rendered by `bake.cjs`.

| File | Holds |
|---|---|
| `scenes.glsl` | One scene function per card, and the shapes they share. |
| `bake.cjs` | Renders each scene in a headless browser and writes the PNGs, and the glyph atlas the rain uses (`godot/project/art/glyphs.png`, a 5x7 pixel font). |

## Bake

You need Node and Playwright with its Chromium (`npm install playwright`,
then `npx playwright install chromium`). From the repository root, bake
every card:

```bash
node Tools/card-art/bake.cjs
```

Or only some cards:

```bash
node Tools/card-art/bake.cjs brute sniffer
```

The committed PNGs are the source of truth: another Chromium or GPU can
bake slightly different pixels, so rebake only the cards you change.

Then open the Godot project once so it imports the new pictures, and look
at them with the gallery (`godot/scripts/gallery.sh`, sheets `cards`,
`card-art` and `breach-cards`).

## Add a card

1. Write a scene function in `scenes.glsl`: it returns the distance to the
   nearest surface and a material number (the list is at the top of the
   file). Keep the subject near the origin; the frame is about 3.5 units
   wide and 2.1 high there.
2. Map the card id to it in `CONTRACT`, `BREACH` or `REGIONS` in
   `bake.cjs`.
3. Bake that card.

A card with no picture still plays: its art window shows rain that never
settles.

## Replace a picture

Drop a greyscale PNG over the card's picture. Keep the
aspect ratio, 368 by 220 pixels (twice the card's art window). Dark
backgrounds work best: the shader maps black to an unlit screen.

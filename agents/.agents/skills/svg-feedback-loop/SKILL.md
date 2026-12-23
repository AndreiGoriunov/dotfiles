---
name: svg-feedback-loop
description: Use whenever creating or editing an SVG (icon, logo, diagram, illustration). Renders the SVG to PNG with ImageMagick and visually inspects it before shipping, instead of trusting the markup.
---

# SVG feedback loop (ImageMagick)

Never ship an SVG you have not rendered and looked at. Valid markup can
still be the wrong picture.

## Loop

1. Write the SVG with a `viewBox`. Prefer explicit geometry over
   transforms stacked on transforms; keep text as text only if the
   target renderer has the font, otherwise convert to paths.

2. Render previews. `-density` must come before the input (it sets
   rasterization resolution); `-resize` after forces a readable size
   regardless of the SVG's intrinsic dimensions — a 24x24 icon at
   density 200 is only ~50px, too small to judge.

   ```bash
   magick -background white -density 384 asset.svg -resize 512x512 asset-preview.png
   magick -background white -density 384 asset.svg -resize 32x32 asset-small.png
   ```

   If the asset is transparent or uses `currentColor`, also render on
   black — contrast failures hide on one background:

   ```bash
   magick -background black -density 384 asset.svg -resize 512x512 asset-preview-dark.png
   ```

3. Read the PNGs and inspect the actual pixels. Check: clipping at
   edges, overlapping or hidden elements, alignment, text fit,
   contrast on both backgrounds, and whether it still reads at 32px.

4. Fix defects in the SVG source, never the PNG. Re-render and
   re-inspect after every change. Max 3 passes; if it is not
   converging, report what is still wrong instead of shipping it.

5. Delete the preview PNGs when done, unless asked to keep them.

## Renderer trap

ImageMagick delegates SVG rendering to `rsvg-convert` or Inkscape if
present, and otherwise uses its internal MSVG renderer, which mangles
gradients, filters, text, and clip paths. If a render looks wrong in
ways the markup does not explain, check once:

```bash
magick -list delegate | grep -i svg
```

If only MSVG is available, say so and suggest `brew install librsvg`
rather than "fixing" artifacts the renderer invented.

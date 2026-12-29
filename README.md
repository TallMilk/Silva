# Silva

Silva grows procedural watercolor forests in the whitespace of finished PDFs and LuaLaTeX documents. Write the page first. Silva measures the space around the text and graphics, then grows into the openings it finds.

<img src="examples/forest.png" width="560" alt="A sunlit forest sends two boughs between paragraphs">

[Before](examples/woodland-plain.pdf) · [After](examples/woodland.pdf) · [Five tree species](examples/crowns.png)

[Original résumé](examples/plain.pdf) · [Decorated copy](examples/finished.pdf) · [Field notes](examples/field.pdf) · [Botanical plate](examples/botanical.pdf)

## What's new in 0.4.1

The default mixed planting now grows a continuous forest along the clearer edge of the page. In the example above, the trunk stays in the margin while two branches reach into gaps between paragraphs. Distant trees, low foliage and a shared bank connect the scene.

On a tighter page, Silva looks for smaller pockets where individual trees can grow. Blank pages and pages without a viable site stay untouched. You can keep your existing margins.

## Decorate an existing PDF

Install a current TeX Live distribution with `texlua` on your path, plus Python 3.10 or later. From the repository directory, run these commands in a virtual environment.

```sh
python -m pip install -r requirements.txt
python silva_pdf.py examples/woodland-plain.pdf woodland.pdf --layout forest --clearance 13 --dpi 171
```

This builds the wide-margin example above. Choose a new output filename for each run. For your own document, start with the defaults, then try a cooler forest or a stand of cherry trees.

```sh
python silva_pdf.py report.pdf illustrated.pdf
python silva_pdf.py report.pdf rain.pdf --seed 81 --palette rain
python silva_pdf.py report.pdf orchard.pdf --species cherry --water 0.75
```

The first pass measures **every page** before the renderer starts. It combines character and object bounds with a rendered occupancy map to pick up outlines and other visible marks. Only numeric page geometry and the rendering options pass to Lua. The second pass runs all plans in one local process. Each painted page receives a decorative PDF background under the original content streams. There is no OCR or text reflow.

The example below starts with an ordinary one-column résumé using equal 0.8-inch margins. Silva followed the right edge and spread the grove across the space below the last line. Its contents are fictional.

<img src="examples/document.png" alt="Résumé with a willow, birch and oak sharing the space beneath the skills section" width="540">

## Use in LuaLaTeX

Keep your existing document class and margins. Add one package and compile with LuaLaTeX. This route needs no Python or shell escape.

```tex
\usepackage{silva}
```

Silva inspects each completed page at shipout before adding its artwork. It never inserts layout boxes into paragraphs. The PDF command above is the whole-document alternative, including for documents authored outside LaTeX.

```tex
\SilvaSetup{seed=17,step=1,trees=3,water=.68,clearance=12pt}
```

Copy `silva.sty`, `silva.lua`, and all `silva-*.lua` modules to the project directory or install them on your TeX search path. Compile in a writable directory. Keep both license files when redistributing the code.

- Use `\SilvaOff` or `\SilvaOn` at shipout. To change options between pages, use `\clearpage` before the new settings.
- Use `\usepackage[plain]{silva}` to omit all artwork. For a fully independent baseline, `plain.tex` loads the résumé content without loading Silva.
- The first build can take tens of seconds per page. Subsequent LuaLaTeX builds reuse `silva-*.png` files. Clear those files and `crown-*.png` or `specimen-*.png` after editing renderer code. Higher DPI increases memory use.

## Options

Use `\SilvaSetup{layout=forest}` in LuaLaTeX or `--layout forest` on the command line. The PDF command chooses the page edge automatically.

| Name | Default | Meaning |
|---|---|---|
| layout | auto | auto, forest or adaptive. LuaLaTeX also supports classic. |
| side | auto | LuaLaTeX only. Prefer the left or right edge, or let Silva choose. |
| species | mixed | mixed, oak, birch, spruce, willow or cherry |
| trees | 3 | Limit individual planting sites to 1–6 per page. The forest backdrop and main trunk are separate. |
| palette | glade | glade, honey or rain |
| seed | 17 | Integer from 0 to 2147483646 |
| step | 1 for PDFs, 0 for TeX | Increment the seed per physical page, 0–1000000 |
| clearance | 12 | Extra space around content. Use PDF points on the command line or a TeX length such as 12pt in LaTeX. |
| water | 0.68 | Wet-film mixing from 0 to 1. Zero skips diffusion. |
| strength | 1 | Pigment intensity up to 1. In LaTeX, 0 disables painting. |
| dpi | 144 | 72–300, capped at 3600 pixels high. Try 96 for drafts. |

## Forest layout

| Desired result | Layout | Species |
|---|---|---|
| A continuous forest wherever the page allows | `auto` | `mixed` |
| Individual trees of one species | `auto` | A named species such as `willow` |
| A broadleaf forest with a chosen companion species where space permits | `forest` | A named species such as `birch` |
| Separate trees and small stands, even on a wide page | `adaptive` | Any |
| Original margin illustration in LuaLaTeX | `classic` | Ignores species, tree count and water |

For example, to favor the left edge and add birches where the ground opens up, use this LuaLaTeX setting.

```tex
\SilvaSetup{layout=forest,side=left,species=birch,seed=17,clearance=13pt}
```

The forest planner traces unoccupied paper from both edges. A slowly varying width controls the trunks, while a second, faster profile controls how far the canopy and ground can spread. Brush strokes are fitted to the profiles during rasterization. Larger openings attract extra groups of buds. The tree fork solver connects each group to the leading trunk, checking paths against the protected area. A bank of distant trees and low foliage ties nearby roots together where there is a continuous strip of free paper.

The full border needs a continuous edge with at least 58% of the page height wide enough to support the trunk. Where neither edge qualifies, Silva tries local stands. A page with no viable planting site stays plain.

To build the wide-margin example directly from TeX, run `lualatex woodland.tex`. The two routes measure obstacles differently, so the branches may follow different paths.

## Growth model

1. **Paper.** A distance map on a grid with cells 0.4% of page height protects the typeset content. Candidate roots are tested at several heights. Six horizontal probes estimate crown room, favoring broad openings over thin strips. Nearby sites can form a stand if there is a clear path along the ground.
2. **Light.** Each plant has a local seed, a species-specific crown envelope, a shared wind direction and a variable height. Overlapping crowns lean toward open space. Buds in disputed areas yield to better-positioned neighbours. A barrier separates stands.
3. **Branches.** Broadleaf trees split clusters of viable buds into successively smaller forks. Branch thickness scales with the square root of downstream bud count. Shortcuts are checked for clearance. Blocked paths can take a detour, and unreachable sprays are discarded. Spruce uses a straight leader with narrowing whorls. Willow adds hanging shoots.
4. **Watercolor.** Layered glazes, reflected light, saplings and ground vegetation tie neighbouring trees together. Seven wet-film steps exchange water and pigment between paper cells, then settle pigment as the water evaporates. Fine brush texture remains at print resolution. A final exclusion check protects the original content.

The model is a visual approximation of plant architecture and pigment transport. It does not predict seasonal growth, real irradiance or botanical development over time.

## Boundaries

Use white pages and ordinary left-to-right text. The finished-PDF path skips rotated pages, nonstandard page origins or units, differing crop and media boxes, and pages wider than twice their height. It declines encrypted PDFs and detected signatures. Decorate before signing. A full-page scan, opaque background or oversized graphic can prevent painting. The LuaLaTeX path cannot see arbitrary PDF literals or material added by later hooks. Inspect custom layouts visually.

The artwork is an indexed image marked `/Artifact`. Checks cover extraction and glyph positions in the included documents. Proprietary applicant tracking systems and PDF/UA compliance are unverified. Use the unmodified original for portals requiring graphics-free uploads.

## Reproduce the examples and tests

The examples use TeX Gyre Pagella, TeX Gyre Heros, geometry, fontspec and xcolor. The optional PDF.js comparison needs Node 22+ and `npm install --no-save pdfjs-dist`. Run in a fresh checkout.

```sh
lualatex -halt-on-error plain.tex
python silva_pdf.py plain.pdf finished.pdf
lualatex -halt-on-error resume.tex
lualatex -halt-on-error botanical.tex
lualatex -halt-on-error field-plain.tex
lualatex -halt-on-error field.tex
lualatex -halt-on-error baseline.tex
lualatex -halt-on-error proof.tex
texlua canopy-test.lua
texlua adaptive-test.lua
texlua forest-test.lua
texlua seed-test.lua
python -m unittest test_pdf
python verify.py --proof --finished
node pdfcheck.mjs
```

The Lua tests cover competing neighbours, separated stands, rerouting, pigment balance, wet and dry variants, and deterministic seeds. The PDF fixtures check reversed obstacles and blank, dense and rotated pages. The example checks compare extracted text, glyph positions, fonts, six-point word buffers and the original résumé content stream. The field notes and two-sided proof deliberately stress irregular layouts. The botanical plate holds the planting area constant for comparison.

## Attribution

Silva is MIT licensed. The box traversal and classic margin geometry adapt Kevin Raymond’s [Florilegium](https://github.com/kevinraymond/florilegium) at commit `321de908342498b9b4984deba111bac9b24384a5`. See [LICENSE](LICENSE) and [FLORILEGIUM-LICENSE](FLORILEGIUM-LICENSE). The trees are generated locally from code and seeds. The example images are outputs and are never used as painting assets.

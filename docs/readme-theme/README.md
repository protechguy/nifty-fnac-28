# README theme handoff: FNIRSI archive style

Use this to give a repo's README the same look as **protechguy/nifty-fnac-28**. This guide lives in that repo at [`docs/readme-theme/`](https://github.com/protechguy/nifty-fnac-28/tree/main/docs/readme-theme), next to the reference implementation. The repo is public, so any session can read it:

- `README.md`: the finished layout
- `.github/assets/`: `hero-light.svg`, `hero-dark.svg`, `ports-light.svg`, `ports-dark.svg`, `icon-chip.svg`, `icon-app.svg`, `icon-book.svg`

[`gen.py`](gen.py) draws those SVGs and [`render.mjs`](render.mjs) previews a README the way GitHub shows it. Running `python3 docs/readme-theme/gen.py .` from the repo root regenerates `.github/assets/` byte-for-byte. Reuse them; don't start from scratch.

> **For the Claude session reading this:** match this theme, but draw *this* repo's device from *its own* manual and photos. Don't copy the FNAC-28's shape, ports or specs. Show the owner light and dark previews before opening a PR, and open PRs as drafts.

---

## 1. What the theme is

A README that reads like a product page but stays a plain GitHub README:

1. **Banner**: a full-width illustrated SVG with a drawing of the device on the left and the title block on the right. It has light and dark versions, chosen with `<picture>`.
2. **One badge**: just the checksums CI badge, `flat-square`. No wall of shields.
3. **Nav line**: links to each section, separated by `•`.
4. **Quick download as three icon cards**: firmware, PC app, manual.
5. **Emoji section headings**, tables with a `latest` badge on the newest row, GitHub alerts (`[!TIP]`, `[!NOTE]`, `[!WARNING]`, `[!CAUTION]`), and an FAQ in `<details>` blocks.
6. **Ports diagram** at the top of the upgrade guide: a labelled top view plus edge views, followed by a `[!CAUTION]` box with the device's voltage limits.

## 2. Hard rules

These come from mistakes already made and fixed. Don't relearn them.

- **No version numbers in any SVG.** Versions go in the markdown text (cards and tables) so a release never needs a redraw. The banner pills say *what* is in the archive, not *which version*.
- **Draw everything from scratch.** No vendor photos, logos or traced artwork in the repo. The device is a simple flat illustration.
- **Every fact must be checkable.** Port voltage limits, measurement ranges and button steps come from the manual (`pdftotext -layout` it and quote the page). Release dates come from the vendor's changelog or file names. If a fact can't be sourced, leave it out. An earlier draft had a timeline with made-up dates, and it was scrapped.
- **Trace proportions from the real unit.** Ask the owner for product photos, and use the manual's panel drawings. Measure the body aspect ratio, where each port and button sits along the long edge (as a fraction of the width), and plug sizes. The first FNAC-28 drawing was squashed (2.8:1 against a real 1.54:1) and had wrong plugs.
- **Check orientation.** Draw the top view and every edge view the same way round, and show the plug stubs on the edge views so the orientation is obvious. Manuals sometimes draw an edge mirrored, as if seen from outside; the FNAC-28 output edge was mirrored until it was checked against a photo.
- **Use system fonts only.** GitHub serves README SVGs as images, so web fonts never load. Use the font stacks below.
- **Respect reduced motion.** The banner's only animation must stop under `prefers-reduced-motion`.
- **Keep the artwork out of the checksums.** Put assets in `.github/assets/`, outside the checksum script's file filters, and run the checksum check after every change.

## 3. Design tokens

### Fonts

```text
Sans: -apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif
Mono: ui-monospace,SFMono-Regular,'SF Mono',Menlo,Consolas,'Liberation Mono',monospace
```

### Palette (GitHub Primer colors, so it sits naturally on github.com)

| Token | Light | Dark | Use |
|---|---|---|---|
| bg1 | `#f6f8fa` | `#0d1117` | banner gradient start, diagram background |
| bg2 | `#eaeef2` | `#161b22` | banner gradient end |
| ink | `#1f2328` | `#e6edf3` | titles, labels |
| muted | `#59636e` | `#9198a1` | subtitles, uppercase headings |
| line | `#d0d7de` | `#30363d` | borders, grid |
| accent | `#0969da` | `#4493f8` | eyebrow text, data-port leader lines, flow line |
| ok | `#1a7f37` | `#3fb950` | flashing-path leader lines, "verified" pill text |
| okbg | `#dafbe1` | `#12261e` | "verified" pill fill |
| pill | `#ddf4ff` | `#121d2f` | info pill fill |
| pillink | `#0550ae` | `#79c0ff` | info pill text |
| edge | `#57606a` | `#768390` | device outline stroke |
| metal | `#afb8c1` | `#8c959f` | plugs, port rims |
| metal2 | `#8c959f` | `#6e7681` | plug detail |

These device colors are the same in both themes: body `#2d333b`, inner face `#0b0d10`, button caps `#1c2128`, socket openings `#05070a`, screen `#000000`, silkscreen text `#adbac7`, screen value text `#f0f3f6`. Screen accents should match the real display. The FNAC-28 uses orange `#f0883e`, green `#3fb950` and blue `#4493f8`.

## 4. Components

### Banner (`hero-light.svg` / `hero-dark.svg`)

- `viewBox="0 0 1600 520"`, `rx="24"`, a diagonal gradient from bg1 to bg2, then a 32 px grid pattern (stroke `line`, opacity 0.55).
- A radial glow in `accent` at opacity 0.18 behind the device.
- The device on the left, centered vertically around x 380.
- An animated dotted "current flow" line from the input plug to the output plug: stroke `accent`, 3 px, `stroke-dasharray="2 14"`, a `stroke-dashoffset` animation over 1.6 s, disabled under `prefers-reduced-motion`.
- Text column at x 800:
  - Eyebrow: 26 px, weight 600, letter-spacing 3, `accent`, uppercase (e.g. `FNIRSI USB-C POWER TESTER`)
  - Model: 96 px, weight 800, `ink`
  - Subtitle: 44 px, weight 300, `ink`: `Firmware archive`
  - Tagline: 24 px, `muted`: `Official files, byte-identical to FNIRSI's downloads.`
  - Pills at y 404: 44 px tall, `rx 22`, 20 px weight 600 text, width `34 + 11.4 × characters`, 14 px gap, stroke in the pill's text color at 0.35 opacity. Blue info pills: `Firmware`, `PC app`, `Manual`. One green pill: `✓ SHA-256 verified`.
- Keep everything inside the 1600 px width. Render it and look before committing; long taglines and extra pills overflow.

### Header markup

```html
<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.svg">
  <img alt="FNIRSI <MODEL> firmware archive: every firmware, PC app and manual, byte-identical to FNIRSI's downloads" src=".github/assets/hero-light.svg" width="100%">
</picture>

[![Checksums](https://img.shields.io/github/actions/workflow/status/<OWNER>/<REPO>/checksums.yml?branch=main&label=checksums&style=flat-square)](https://github.com/<OWNER>/<REPO>/actions/workflows/checksums.yml)

[3D demo](#-3d-demo) • [Firmware](#-firmware) • [PC software](#-pc-software) • [Manuals](#-manuals) • [Upgrade guide](#-upgrade-guide) • [FAQ](#-faq) • [About](#-about-this-archive)

</div>
```

### Quick-download cards

Icons are 64×64 SVGs drawn with 4 px strokes in `#0969da`, which reads well on both themes. Copy them from the reference repo. They're generic (chip, monitor with a chart, open book) and work for any device.

```html
## ⬇️ Quick download

<table>
<tr>
<td align="center" width="33%"><img src=".github/assets/icon-chip.svg" width="44" alt=""><br><b>Firmware vX.YY</b><br><sub>latest · Month YYYY</sub><br><br><a href="<FOLDER>/<FILE>.ufn?raw=true"><code><FILE>.ufn</code></a></td>
<td align="center" width="33%"><img src=".github/assets/icon-app.svg" width="44" alt=""><br><b>UsbMeter vX.Y.Z</b><br><sub>Windows flashing and logging app</sub><br><br><a href="<ZIP>?raw=true"><code><ZIP></code></a></td>
<td align="center" width="33%"><img src=".github/assets/icon-book.svg" width="44" alt=""><br><b>User manual vX</b><br><sub>languages · N pages</sub><br><br><a href="<PDF>?raw=true"><code><PDF></code></a></td>
</tr>
</table>
```

A release updates only the card's `<b>` title, its `<sub>` line, and the link and `<code>` file name. Keep the HTML structure as it is.

### Sections and headings

| Heading | Notes |
|---|---|
| `## ⬇️ Quick download` | the cards, then a `[!TIP]` pointing at the upgrade guide |
| `## 🧊 3D demo` | right after the cards, if the repo has a demo: a centered 560 px GIF recorded from it (`demo-light.gif` / `demo-dark.gif`) that links to the live page, then a short paragraph saying it's unofficial |
| `## 🛒 Buy This Now` | optional, after the 3D demo and in the nav line: the Amazon affiliate disclosure, then an Item / Where to buy table with one row per product |
| `## 🔧 Firmware` | version table, newest first, `![latest](https://img.shields.io/badge/latest-2ea44f?style=flat-square)` on the top row |
| `## 💻 PC software` | same table style; `[!NOTE]` for OS support, `[!WARNING]` for apps to avoid |
| `## 📖 Manuals` | table, plus a `<sub>` line saying where the English section and upgrade steps start |
| `## 🚀 Upgrade guide` | ports diagram, `[!CAUTION]` limits, mermaid `flowchart LR`, numbered steps, `[!WARNING]` |
| `## ❓ FAQ` | `<details><summary><b>Question?</b></summary><br>` blocks |
| `## 🔐 Checksums` | verify commands per OS, full list in a `<details>` |
| `## 📁 About this archive` | unofficial notice, links to sibling archives, repo layout and "Adding a new release" in `<details>` |

End with a centered `<sub>Spotted a newer FNIRSI release? Open a pull request.</sub>`.

### Ports diagram (`ports-light.svg` / `ports-dark.svg`)

- `viewBox="0 0 1600 H"` (about 980 for three views), `rx 18`, fill `bg1`, stroke `line`.
- Three stacked views: **TOP**, then each edge that has ports or buttons (FNAC-28: **BUTTON EDGE**, **OUTPUT EDGE**). View headings are 24 px, weight 700, letter-spacing 2, uppercase, `muted`, at x 48.
- All views share one scale (1.4 for the FNAC-28) and one left edge, so ports line up between views.
- Edge views include short plug stubs at each end, at the plugs' real relative thickness, so orientation is obvious.
- Labels: a leader line (2.5 px, with a 6 px dot on the port), a title in 32 px weight 700 `ink`, and a subtitle in 26 px `muted` with the limit or role (e.g. `max 24 V`, `flash from here · max 16 V`). Left labels are end-anchored at x 470; right labels start at x 1110.
- Color meaning: **`accent` blue** for data ports (inputs, outputs). **`ok` green** for the flashing path (the PC port and the button you hold).
- After the diagram, add a `[!CAUTION]` with the manual's limits, saying they come from the manual's precautions.

### Drawing the device

Work in unit coordinates for the body (FNAC-28: W 300, H 195, edge thickness 58), and define every port and button position once as a constant shared by all views:

- Body: a rounded rect (corner radius about 7% of W) in the body color, an `edge` stroke, and an inset inner face.
- Screen: positioned and sized from the photo, with the real display's row layout and accent colors, and plausible readings (V × A ≈ W).
- Silkscreen labels (`◂IN`, `IN▸`, `OUT ▼`, the USB trident) in `#adbac7` at about 10–11 units.
- Plugs: USB-A shows its two latch holes; USB-C is a flat rounded plug. Never draw a male plug as a socket opening.
- Buttons that stick out of an edge show as small bumps on the top view.

[`gen.py`](gen.py) has all of this as `device()`, `edge()`, `usb_a_plug()`, `usb_c_plug()`, `usb_icon()`, `hero()`, `ports()` and `icon()`. Copy it into the new repo, then replace the geometry constants and the contents of `device()` and `edge()` for the new model, and update the banner's eyebrow and model text in `hero()`. Keep the rest. It writes to `.github/assets/` relative to the path you pass it.

## 5. Workflow for a new repo

1. Read the reference repo's `README.md` and `.github/assets/`.
2. Pull the facts from the target device's manual: port names, limits, ranges and the upgrade steps. Ask the owner for product photos.
3. Draw the device, generate the light and dark banner and diagram, and copy the three icons.
4. Rebuild the README header, Quick download and Upgrade guide as above. Keep the repo's existing content, tables and warnings.
5. Preview with [`render.mjs`](render.mjs). Set it up in a scratch folder outside the repo:

   ```sh
   cp docs/readme-theme/render.mjs /tmp/preview/ && cd /tmp/preview
   npm i markdown-it markdown-it-github-alerts markdown-it-anchor
   curl -sSLo gh-md.css https://cdn.jsdelivr.net/npm/github-markdown-css@5/github-markdown.css
   curl -sSLo mermaid.min.js https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.min.js
   ```

   Then copy the repo's `README.md` and `.github/` into a folder such as `/tmp/preview/R` and run `node render.mjs R R`. It needs Playwright with Chromium. It saves `R-light.png`, `R-dark.png` and first-screen crops (`R-light-top.png`, `R-dark-top.png`). Look at both themes; check for overflow, clipped labels and orientation.
6. Show the owner the screenshots before committing. Let them compare options if they ask.
7. Run the repo's checksum check, commit on a `claude/...` branch, push, and open a **draft** PR. Wait for CI.
8. If the repo has a scheduled release-check task, update its instructions: the quick-download cards are HTML, the banner and diagram must not be edited for releases, and the `latest` badge moves to the new table row.

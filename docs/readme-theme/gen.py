"""Reference generator for the FNIRSI archive README theme (light + dark SVGs).
See README.md in this folder. Geometry below is the FNAC-28; redraw device() and edge() for other models.
Run from the repo root: python3 docs/readme-theme/gen.py .   (rewrites .github/assets/*.svg)

Everything is drawn from scratch: no FNIRSI photos or logos. Fonts are system
stacks because GitHub serves README SVGs as images, which can't load web fonts.
"""
import os, sys

ROOT = sys.argv[1]
SANS = "-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif"
MONO = "ui-monospace,SFMono-Regular,'SF Mono',Menlo,Consolas,'Liberation Mono',monospace"

PAL = {
    "light": dict(bg1="#f6f8fa", bg2="#eaeef2", ink="#1f2328", muted="#59636e", line="#d0d7de",
                  accent="#0969da", card="#ffffff", body="#2d333b", body2="#22272e", edge="#57606a",
                  metal="#afb8c1", metal2="#8c959f", glow="#0969da22", pill="#ddf4ff", pillink="#0550ae",
                  ok="#1a7f37", okbg="#dafbe1"),
    "dark": dict(bg1="#0d1117", bg2="#161b22", ink="#e6edf3", muted="#9198a1", line="#30363d",
                 accent="#4493f8", card="#161b22", body="#2d333b", body2="#1c2128", edge="#768390",
                 metal="#8c959f", metal2="#6e7681", glow="#4493f833", pill="#121d2f", pillink="#79c0ff",
                 ok="#3fb950", okbg="#12261e"),
}


def write(path, svg):
    path = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


# Unit geometry, traced from FNIRSI's photos and manual drawings (manual pp. 13-14).
# Body is about 1.54:1. Positions along the long axis are fractions of W with the
# USB-A plug on the left, the same way round for the top view and both edge views.
W, H, T = 300, 195, 58          # body width, depth (top view), thickness (edge views)
BTN_X = (147, 198, 249)         # button centres, 0.49 / 0.66 / 0.83 W
PWR_X = 76                      # USB-C power/PC port centre on the button edge
OUT_A_X, OUT_C_X = 96, 202.5    # output sockets on the output edge
SILK = "#adbac7"


def usb_a_plug(p, y_mid, thick=None):
    """USB-A plug sticking out of the left end. Top view shows the two latch holes."""
    if thick:
        return f'<rect x="-64" y="{y_mid - thick / 2}" width="66" height="{thick}" rx="2" fill="{p["metal"]}"/>'
    g = f'<rect x="-64" y="{y_mid - 33}" width="66" height="66" rx="2" fill="{p["metal"]}"/>'
    g += f'<rect x="-64" y="{y_mid - 33}" width="66" height="7" fill="#ffffff" opacity="0.18"/>'
    for dy in (-15, 15):
        g += f'<rect x="-38" y="{y_mid + dy - 4.5}" width="8" height="9" rx="1.5" fill="#8f8240" stroke="{p["metal2"]}"/>'
    return g


def usb_c_plug(p, y_mid, thick=None):
    """USB-C plug sticking out of the right end: a flat metal plug, not a socket."""
    h = thick or 47
    g = f'<rect x="298" y="{y_mid - h / 2}" width="44" height="{h}" rx="{3 if thick else 6}" fill="{p["metal"]}"/>'
    if not thick:
        g += f'<rect x="298" y="{y_mid - h / 2}" width="44" height="6" fill="#ffffff" opacity="0.18"/>'
        g += f'<rect x="300" y="{y_mid - h / 2}" width="4" height="{h}" fill="{p["metal2"]}" opacity="0.7"/>'
    return g


def usb_icon(x, y):
    return (f'<g transform="translate({x},{y})" stroke="{SILK}" fill="{SILK}" stroke-width="1.6" stroke-linecap="round">'
            '<path d="M0 8H20" fill="none"/><circle cx="0" cy="8" r="2.4" stroke="none"/><path d="M20 4.5L26 8L20 11.5Z" stroke="none"/>'
            '<path d="M6 8L10 2H15" fill="none"/><rect x="14.5" y="0" width="4" height="4" stroke="none"/>'
            '<path d="M9 8L13 14H16" fill="none"/><circle cx="17" cy="14" r="2" stroke="none"/></g>')


def device(p, x, y, s=1.0, flow=True):
    """Top view of the tester, with (x, y) the body's top-left corner."""
    g = f'<g transform="translate({x},{y}) scale({s})">'
    if flow:
        g += (f'<path class="flow" d="M -40 140 Q 150 330 330 130" fill="none" stroke="{p["accent"]}" '
              'stroke-width="3" stroke-linecap="round" stroke-dasharray="2 14"/>')
    mid = H / 2
    g += usb_a_plug(p, mid) + usb_c_plug(p, mid)
    # the three buttons poke out of the top edge
    for cx in BTN_X:
        g += f'<rect x="{cx - 13}" y="-9" width="26" height="16" rx="4" fill="{p["body"]}" stroke="{p["edge"]}" stroke-width="1.5"/>'
        g += f'<rect x="{cx - 5}" y="-7" width="10" height="10" rx="2" fill="#ffffff" opacity="0.10"/>'
    g += f'<rect x="0" y="0" width="{W}" height="{H}" rx="22" fill="{p["body"]}" stroke="{p["edge"]}" stroke-width="2"/>'
    g += f'<rect x="9" y="15" width="{W - 18}" height="{H - 24}" rx="15" fill="#0b0d10"/>'
    g += usb_icon(62, 34)
    g += f'<text x="18" y="{mid + 4}" font-family="{SANS}" font-size="11" font-weight="700" fill="{SILK}">◂IN</text>'
    g += f'<text x="{W - 18}" y="{mid + 4}" text-anchor="end" font-family="{SANS}" font-size="11" font-weight="700" fill="{SILK}">IN▸</text>'
    for cx in (92, 198):
        g += f'<text x="{cx}" y="174" text-anchor="middle" font-family="{SANS}" font-size="10" font-weight="700" fill="{SILK}">OUT</text>'
        g += f'<text x="{cx}" y="184" text-anchor="middle" font-family="{SANS}" font-size="8" fill="{SILK}">▼</text>'
    # screen: U / I / W rows with coloured letters, as on the real unit
    sx, sy, sw, sh = 87, 70, 126, 78
    g += f'<rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" rx="3" fill="#000000"/>'
    rows = [("U", "#f0883e", "5.0831", "V"), ("I", "#3fb950", "1.9472", "A"), ("W", "#4493f8", "9.8978", "W")]
    for i, (k, c, v, u) in enumerate(rows):
        base = sy + 26 * i + 19
        g += f'<text x="{sx + 6}" y="{base}" font-family="{SANS}" font-size="18" font-weight="800" fill="{c}">{k}</text>'
        g += f'<text x="{sx + 27}" y="{base}" font-family="{SANS}" font-size="17" font-weight="700" fill="#f0f3f6">{v}</text>'
        g += f'<text x="{sx + sw - 6}" y="{base}" text-anchor="end" font-family="{SANS}" font-size="14" font-weight="700" fill="#f0f3f6">{u}</text>'
        if i < 2:
            g += f'<line x1="{sx + 6}" y1="{base + 5}" x2="{sx + sw - 6}" y2="{base + 5}" stroke="#57606a" stroke-width="0.8"/>'
    g += '</g>'
    return g


def edge(p, x, y, s, kind):
    """Edge view, USB-A plug stub on the left. kind is 'buttons' or 'outputs'."""
    mid = T / 2
    g = f'<g transform="translate({x},{y}) scale({s})">'
    g += usb_a_plug(p, mid, thick=24) + usb_c_plug(p, mid, thick=12)
    g += f'<rect x="0" y="0" width="{W}" height="{T}" rx="14" fill="{p["body"]}" stroke="{p["edge"]}" stroke-width="2"/>'
    if kind == "buttons":
        g += f'<rect x="40" y="8" width="73" height="{T - 16}" rx="6" fill="{p["body2"]}" stroke="{p["edge"]}" stroke-width="1"/>'
        g += f'<rect x="{PWR_X - 22}" y="{mid - 7.5}" width="44" height="15" rx="7.5" fill="#05070a" stroke="{p["metal"]}" stroke-width="3"/>'
        for cx, t in zip(BTN_X, ("‹", "OK", "›")):
            g += f'<circle cx="{cx}" cy="{mid}" r="15" fill="#1c2128" stroke="{SILK}" stroke-width="2"/>'
            g += (f'<text x="{cx}" y="{mid + (4 if t == "OK" else 6)}" text-anchor="middle" font-family="{SANS}" '
                  f'font-size="{11 if t == "OK" else 18}" font-weight="800" fill="#e6edf3">{t}</text>')
    else:
        g += f'<rect x="{OUT_A_X - 36}" y="{mid - 13}" width="72" height="26" rx="2" fill="#05070a" stroke="{p["metal"]}" stroke-width="3"/>'
        g += f'<rect x="{OUT_A_X - 30}" y="{mid - 9}" width="60" height="9" rx="1" fill="#3f8f5a"/>'
        g += f'<rect x="{OUT_C_X - 25.5}" y="{mid - 7.5}" width="51" height="15" rx="7.5" fill="#05070a" stroke="{p["metal"]}" stroke-width="3"/>'
    g += '</g>'
    return g


def hero(theme):
    p = PAL[theme]
    w, h = 1600, 520
    # No version numbers here, so the banner never goes stale when FNIRSI ships an update.
    pills = [("Firmware", p["pill"], p["pillink"]), ("PC app", p["pill"], p["pillink"]),
             ("Manual", p["pill"], p["pillink"]), ("✓ SHA-256 verified", p["okbg"], p["ok"])]
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-label="FNIRSI FNAC-28 Archive">
<style>.flow{{animation:flow 1.6s linear infinite}}@keyframes flow{{to{{stroke-dashoffset:-32}}}}
@media (prefers-reduced-motion:reduce){{.flow{{animation:none}}}}</style>
<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{p["bg1"]}"/><stop offset="1" stop-color="{p["bg2"]}"/></linearGradient>
<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{p["accent"]}" stop-opacity="0.18"/><stop offset="1" stop-color="{p["accent"]}" stop-opacity="0"/></radialGradient>
<pattern id="grid" width="32" height="32" patternUnits="userSpaceOnUse"><path d="M32 0H0V32" fill="none" stroke="{p["line"]}" stroke-width="1" opacity="0.55"/></pattern></defs>
<rect width="{w}" height="{h}" rx="24" fill="url(#bg)"/>
<rect width="{w}" height="{h}" rx="24" fill="url(#grid)"/>
<ellipse cx="380" cy="260" rx="380" ry="230" fill="url(#glow)"/>
{device(p, 199, 123, 1.3)}
<text x="800" y="168" font-family="{SANS}" font-size="26" font-weight="600" letter-spacing="3" fill="{p["accent"]}">FNIRSI USB-C POWER TESTER</text>
<text x="796" y="262" font-family="{SANS}" font-size="96" font-weight="800" fill="{p["ink"]}">FNAC-28</text>
<text x="800" y="318" font-family="{SANS}" font-size="44" font-weight="300" fill="{p["ink"]}">Firmware archive</text>
<text x="800" y="370" font-family="{SANS}" font-size="24" fill="{p["muted"]}">Official files, byte-identical to FNIRSI's downloads.</text>
'''
    x = 800
    for text, bg, ink in pills:
        wpx = 34 + len(text) * 11.4
        svg += f'<rect x="{x}" y="404" width="{wpx:.0f}" height="44" rx="22" fill="{bg}" stroke="{ink}" stroke-opacity="0.35"/>'
        svg += f'<text x="{x + wpx / 2:.0f}" y="433" text-anchor="middle" font-family="{SANS}" font-size="20" font-weight="600" fill="{ink}">{text}</text>'
        x += wpx + 14
    svg += '</svg>'
    write(f".github/assets/hero-{theme}.svg", svg)


def icon(name, color):
    paths = {
        "chip": '<rect x="14" y="14" width="36" height="36" rx="6" fill="none" stroke="C" stroke-width="4"/><rect x="24" y="24" width="16" height="16" rx="2" fill="C"/>'
                + ''.join(f'<path d="M{a} 6v8M{a} 50v8M6 {a}h8M50 {a}h8" stroke="C" stroke-width="4" stroke-linecap="round"/>' for a in (24, 32, 40)),
        "app": '<rect x="6" y="12" width="52" height="34" rx="5" fill="none" stroke="C" stroke-width="4"/><path d="M2 54h60" stroke="C" stroke-width="4" stroke-linecap="round"/><path d="M14 36l9-9 7 6 12-13" fill="none" stroke="C" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>',
        "book": '<path d="M32 14c-6-5-16-6-26-4v40c10-2 20-1 26 4 6-5 16-6 26-4V10c-10-2-20-1-26 4z" fill="none" stroke="C" stroke-width="4" stroke-linejoin="round"/><path d="M32 14v40" stroke="C" stroke-width="4"/>',
    }
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">{paths[name].replace("C", color)}</svg>'


def ports(theme):
    """Annotated top view plus both edges. Port roles and limits from the manual (pp. 13-14, 25)."""
    p = PAL[theme]
    w, h = 1600, 980
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-label="FNAC-28 ports and buttons">'
    svg += f'<rect x="1" y="1" width="{w-2}" height="{h-2}" rx="18" fill="{p["bg1"]}" stroke="{p["line"]}" stroke-width="2"/>'

    def label(x, y, tx, ty, t1, t2, anchor, c):
        dx = 12 if anchor == "start" else -12
        s = f'<path d="M{x} {y} L{tx} {ty}" stroke="{c}" stroke-width="2.5" fill="none"/><circle cx="{x}" cy="{y}" r="6" fill="{c}"/>'
        s += f'<text x="{tx + dx}" y="{ty - 4}" text-anchor="{anchor}" font-family="{SANS}" font-size="32" font-weight="700" fill="{p["ink"]}">{t1}</text>'
        s += f'<text x="{tx + dx}" y="{ty + 32}" text-anchor="{anchor}" font-family="{SANS}" font-size="26" fill="{p["muted"]}">{t2}</text>'
        return s

    def heading(y, t):
        return f'<text x="48" y="{y}" font-family="{SANS}" font-size="24" font-weight="700" letter-spacing="2" fill="{p["muted"]}">{t}</text>'

    io, pc = p["accent"], p["ok"]
    sc, bx = 1.4, 590                       # scale and body left edge for all three views
    X = lambda u: bx + u * sc               # unit x -> canvas x
    # top view
    svg += heading(64, "TOP")
    ty = 110
    svg += device(p, bx, ty, sc, flow=False)
    svg += label(X(-31), ty + H / 2 * sc, 470, 300, "Input · USB-A plug", "max 24 V", "end", io)
    svg += label(X(320), ty + H / 2 * sc, 1110, 300, "Input · USB-C plug", "max 24 V", "start", io)
    # button edge (the top edge in the view above)
    ey = 480
    svg += heading(ey - 30, "BUTTON EDGE")
    svg += edge(p, bx, ey, sc, "buttons")
    svg += label(X(PWR_X), ey + T * sc, 470, ey + 150, "USB-C power / PC port", "flash from here · max 16 V", "end", pc)
    svg += label(X(BTN_X[1]), ey + T * sc, 1110, ey + 150, "Hold OK, then plug in", "enters firmware upgrade mode", "start", pc)
    # output edge (the bottom edge, under the OUT arrows)
    oy = 760
    svg += heading(oy - 30, "OUTPUT EDGE")
    svg += edge(p, bx, oy, sc, "outputs")
    svg += label(X(OUT_A_X), oy + T * sc, 470, oy + 150, "Output · USB-A socket", "to the phone or load", "end", io)
    svg += label(X(OUT_C_X), oy + T * sc, 1110, oy + 150, "Output · USB-C socket", "to the phone or load", "start", io)
    svg += '</svg>'
    write(f".github/assets/ports-{theme}.svg", svg)


for t in ("light", "dark"):
    hero(t); ports(t)
for name, c in (("chip", "#0969da"), ("app", "#0969da"), ("book", "#0969da")):
    write(f".github/assets/icon-{name}.svg", icon(name, c))
print("ok")

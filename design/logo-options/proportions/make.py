"""Proportion variants of the Satellite dish: same design, different size and weights.
Writes one SVG per variant (with {{TOP}}/{{BOTTOM}} placeholders) and variants.json."""
import json, math

def dish(span_pct, dish_w, arm_w, knob_r):
    span = span_pct / 100 * 1024
    c45 = math.cos(math.radians(45))
    R = (span - dish_w / 2 - knob_r) / (1 + c45)
    xmin, xmax = -R - dish_w / 2, c45 * R + knob_r
    cx = 512 - (xmin + xmax) / 2
    cy = 512 + (xmin + xmax) / 2
    P = lambda r, d: (cx + r * math.cos(math.radians(d)), cy + r * math.sin(math.radians(d)))
    a, b, k = P(R, 45), P(R, 225), P(R, -45)
    top, bottom = cy - c45 * R - knob_r, cy + R + dish_w / 2
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#23262D"/><stop offset="1" stop-color="#0C0D10"/></linearGradient>
    <linearGradient id="fg" gradientUnits="userSpaceOnUse" x1="0" y1="{top:.0f}" x2="0" y2="{bottom:.0f}"><stop offset="0" stop-color="{{{{TOP}}}}"/><stop offset="1" stop-color="{{{{BOTTOM}}}}"/></linearGradient>
    <radialGradient id="glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{{{{BOTTOM}}}}" stop-opacity="0.22"/><stop offset="1" stop-color="{{{{BOTTOM}}}}" stop-opacity="0"/></radialGradient>
  </defs>
  <g id="tile"><rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#glow)"/></g>
  <g id="mark">
  <path d="M {a[0]:.1f} {a[1]:.1f} A {R:.1f} {R:.1f} 0 0 1 {b[0]:.1f} {b[1]:.1f}" fill="none" stroke="url(#fg)" stroke-width="{dish_w}" stroke-linecap="round"/>
  <path d="M {cx:.1f} {cy:.1f} L {k[0]:.1f} {k[1]:.1f}" fill="none" stroke="url(#fg)" stroke-width="{arm_w}" stroke-linecap="round"/>
  <circle cx="{k[0]:.1f}" cy="{k[1]:.1f}" r="{knob_r}" fill="url(#fg)"/>
  </g>
</svg>
'''

variants = [
    # id, label, note, span %, dish stroke, arm stroke, knob radius
    ("orig", "Original", "Before the brief: 52%, the proportions you first chose.", 51.9, 92, 44, 58),
    ("now", "Current", "The brief applied exactly: 74%, everything 103.", 73.6, 103, 103, 65),
    ("a", "A. Original, a bit bigger", "The original proportions grown to 60%.", 60, 92, 44, 58),
    ("b", "B. Original at 64%", "Same again at 64%. Bolder on the Home Screen.", 64, 96, 46, 60),
    ("c", "C. Bigger knob", "64%, with a larger knob so the feed reads at a glance.", 64, 96, 46, 72),
    ("d", "D. Fine needle", "64%, a thinner arm and a big knob: most like a real dish.", 64, 92, 36, 70),
    ("e", "E. Light", "60%, lighter lines throughout. Calm, Orbit-like.", 60, 84, 40, 56),
    ("f", "F. 68%, brief weight", "68% with the brief's 103 dish, but a thin arm.", 68, 103, 50, 68),
    ("g", "G. 70%, brief weight", "Closest to the brief that still reads as a dish.", 70, 103, 52, 70),
    ("h", "H. Heavy dish", "62%, a heavy dish and a slim arm: the bowl dominates.", 62, 112, 44, 64),
]
out = []
for vid, label, note, span, w, a, k in variants:
    open(f"{vid}.svg", "w").write(dish(span, w, a, k))
    out.append(dict(id=vid, label=label, note=note, span=span, dish=w, arm=a, knob=k * 2))
json.dump(out, open("variants.json", "w"), indent=1)
print(len(out), "variants")

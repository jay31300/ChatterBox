#!/usr/bin/env python3
"""Draws the MockingJay bird from scratch: a crested bird in full flight, with a long split tail.

  draw-bird.py icon    the app icon, as an SVG with layered, outlined feathers
  draw-bird.py tiny    the same icon with the plain bird, for 16 and 32 points
  draw-bird.py small   one plain outline in a 100 point square, for the menu bar

The bird is built upright, with y pointing up and its shoulders at 0, 0, and then leant into its flight.
"""
import math, sys

LEAN = 27           # degrees the whole bird leans to the left
LIFT = (31, -3)     # degrees each wing is raised, left then right

num = lambda v: ("%.2f" % v).rstrip("0").rstrip(".")
mix = lambda a, b, t: a + (b - a)*t

def along(values, t):
    """Reads an evenly spaced list at t, from 0 to 1, with straight lines between."""
    x = t*(len(values) - 1); i = min(int(x), len(values) - 2)
    a, b = values[i], values[i+1]
    return tuple(mix(p, q, x - i) for p, q in zip(a, b)) if isinstance(a, tuple) else mix(a, b, x - i)

def smooth(points):
    """A closed curve through the points. A point marked with True is a sharp corner."""
    n = len(points); out = [points[0][:2]]
    def tangent(i):
        if len(points[i]) > 2: return (0, 0)
        a, b = points[i-1], points[(i+1) % n]
        return ((b[0]-a[0])/6, (b[1]-a[1])/6)
    for i in range(n):
        a, b = points[i], points[(i+1) % n]; ta, tb = tangent(i), tangent((i+1) % n)
        out += [(a[0]+ta[0], a[1]+ta[1]), (b[0]-tb[0], b[1]-tb[1]), b[:2]]
    return out

def turn(points, degrees):
    a = math.radians(degrees); c, s = math.cos(a), math.sin(a)
    return [(x*c - y*s, x*s + y*c) for x, y in points]

def feather(x, y, angle, length, root, full, bend):
    """Slim at the root, full past the middle, with a soft point. Bends to one side. Returns outline and quill."""
    a = math.radians(angle); d = (math.cos(a), math.sin(a)); n = (-d[1], d[0])
    def p(t, u):
        u += bend*t*t
        return (x + d[0]*length*t + n[0]*u, y + d[1]*length*t + n[1]*u)
    shape = [p(0, -root), p(.25, -root), p(.4, -full), p(.64, -full), p(.82, -full), p(.95, -full*.6), p(1, 0),
             p(.98, full*.6), p(.88, full*.95), p(.68, full), p(.45, full), p(.25, root), p(0, root),
             p(-.04, root*.4), p(-.04, -root*.4), p(0, -root)]
    return shape, [p(.06, 0), p(.35, 0), p(.65, 0), p(.93, 0)]

# The right wing. The arm runs shoulder, elbow, wrist, hand.
ARM = [(3, 1), (10, 7), (19, 12), (29, 13.5), (38, 12), (45, 9)]
def row(count, angles, lengths, root, full, bend, start=0, end=1):
    """Feathers hanging from the arm, hand first so that each overlaps the one outside it."""
    out = []
    for i in reversed(range(count)):
        t = i/(count - 1); x, y = along(ARM, mix(start, end, t))
        out.append(feather(x, y, along(angles, t), along(lengths, t), root, mix(full, full*.86, t), bend))
    return out

ANGLES = [-98, -84, -70, -54, -34, -12, 8]
def wing(simple):
    if simple:
        return [row(9, ANGLES, [25, 30, 34, 39, 45, 47, 40], 3.8, 4.4, 3)]
    return [row(15, ANGLES, [25, 30, 34, 39, 45, 47, 40], 2.1, 3.15, 3),
            row(13, ANGLES, [17, 20, 23, 25, 27, 27, 22], 1.8, 2.6, 1.4),
            row(12, ANGLES, [11, 13, 15, 16, 17, 16, 12], 1.5, 2.1, .6),
            row(11, ANGLES, [6.5, 7.6, 8.6, 9.4, 9.6, 9, 6.5], 1.2, 1.6, .2)]
# The leading edge of the wing, over the roots of the feathers.
EDGE = smooth([(1, 4), (9, 9.6), (18, 14.4), (29, 16), (39, 14.6), (49, 11, True), (39, 12.6), (29, 13), (19, 10.8), (10, 5), (3, -3)])

# Body with the head in profile, looking right along a slim bill.
BODY = smooth([(0, -35), (-5.4, -27), (-8.5, -14), (-8.3, -2), (-5.6, 8), (-4.2, 17), (-4.6, 23.5), (-10.5, 28, True), (-4, 29.4),
               (2, 29), (6.4, 26.4), (8.6, 23.8, True), (16, 23), (28.5, 24.4, True), (16, 20.2), (8.2, 19.8, True), (6, 15), (7.6, 4),
               (8.7, -10), (6, -25)])
def tail(simple):
    if simple:
        return [feather(-1.5, -27, -106, 38, 3.2, 4, -6), feather(1.5, -27, -74, 38, 3.2, 4, 6)]
    sides = [(.4, 92, 20, 2.2), (1, 97, 24, 2.3), (1.7, 102, 31, 2.3), (2.4, 106, 39, 2.3), (3, 110, 46, 2.4)]
    out = []
    for x, angle, length, full in sides:
        bend = length*.16
        out += [feather(-x, -26, -angle, length, 1.5, full, -bend), feather(x, -26, angle - 180, length, 1.5, full, bend)]
    return out

mirror = lambda points: [(-x, y) for x, y in points]
def placed(points, side=0):
    """Lifts a wing if asked, leans the bird, and turns y to point down for drawing."""
    if side: points = turn(points, side*LIFT[side > 0]) if side > 0 else mirror(turn(points, LIFT[0]))
    return [(x, -y) for x, y in turn(points, LEAN)]

def path(s, q=lambda p: p):
    f = lambda p: num(q(p)[0]) + " " + num(q(p)[1])
    return "M " + f(s[0]) + "".join(" C " + " ".join(map(f, s[i:i+3])) for i in range(1, len(s), 3)) + " Z"

def area(s):
    pts = [s[0]] + s[3::3]
    return sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(pts, pts[1:] + pts[:1]))

def fit(parts, size, margin):
    xs = [x for s in parts for x, _ in s]; ys = [y for s in parts for _, y in s]
    k = (size - 2*margin)/max(max(xs) - min(xs), max(ys) - min(ys)); mx, my = (max(xs) + min(xs))/2, (max(ys) + min(ys))/2
    return k, size/2 - mx*k, size/2 - my*k

def small():
    parts = [placed(s, side) for side in (-1, 1) for s in [f for r in wing(True) for f, _ in r] + [EDGE]]
    parts += [placed(f) for f, _ in tail(True)] + [placed(BODY)]
    # Every part turns the same way, so that overlaps fill instead of cancelling out.
    parts = [s if area(s) > 0 else s[::-1] for s in parts]
    k, dx, dy = fit(parts, 100, 2)
    return " ".join(path(s, lambda p: (round(p[0]*k + dx, 1), round(p[1]*k + dy, 1))) for s in parts)

def icon(plain=False):
    shapes, gradients, everything = [], [], []
    def draw(shape, quill, side, near, far, line, width):
        shape, quill = placed(shape, side), placed(quill, side); everything.append(shape)
        g = f"f{len(gradients)}"; (ax, ay), (bx, by) = quill[0], quill[-1]
        gradients.append(f'<linearGradient id="{g}" gradientUnits="userSpaceOnUse" x1="{num(ax)}" y1="{num(ay)}" x2="{num(bx)}" y2="{num(by)}">'
                         f'<stop offset=".1" stop-color="{near}"/><stop offset="1" stop-color="{far}"/></linearGradient>')
        shapes.append(f'<path d="{path(shape)}" fill="url(#{g})" stroke="{line}" stroke-width="{width}"/>')
        q = [num(v) for p in quill for v in p]
        shapes.append(f'<path d="M {q[0]} {q[1]} C {" ".join(q[2:])}" stroke="{line}" stroke-width="{num(width*.6)}" opacity=".75"/>')
    for s, quill in tail(False): draw(s, quill, 0, "#123F9E", "#E4F1FF", "#15439F", .42)
    tones = [("#1F63D6", "#EAF4FF", "#15439F"), ("#1B56C4", "#A9D0FC", "#123A8C"), ("#1546A6", "#5E9FF0", "#0F3179"), ("#103583", "#2F74DA", "#0C2862")]
    for side in (-1, 1):
        for feathers, (near, far, line) in zip(wing(False), tones):
            for s, quill in feathers: draw(s, quill, side, near, far, line, .42)
        shapes.append(f'<path d="{path(placed(EDGE, side))}" fill="#123A8C" stroke="#0E2E6E" stroke-width=".3"/>')
    shapes.append(f'<path d="{path(placed(BODY))}" fill="url(#body)" stroke="#0E2E6E" stroke-width=".36"/>')
    # Short strokes that suggest the soft feathers of the breast.
    for y in range(4, -28, -4):
        for x in ((-3.4, 0, 3.4) if y % 8 else (-1.7, 1.7)):
            if abs(x) > 5.6 + y*.12: continue
            a, b, c = placed([(x - 1.3, y), (x, y - 2.2), (x + 1.3, y)])
            shapes.append(f'<path d="M {num(a[0])} {num(a[1])} Q {num(b[0])} {num(b[1])} {num(c[0])} {num(c[1])}" stroke="#2A62C0" stroke-width=".36" opacity=".7"/>')
    (ex, ey), = placed([(3.6, 24.4)])
    shapes.append(f'<circle cx="{num(ex)}" cy="{num(ey)}" r="1.1" fill="#fff"/>')
    k, dx, dy = fit(everything + [placed(BODY)], 1024, 142)
    bird = f'<g transform="translate({num(dx)} {num(dy)}) scale({num(k)})" stroke-linejoin="round" stroke-linecap="round" fill="none">{"".join(shapes)}</g>'
    if plain: bird = f'<path transform="translate(162 162) scale(7)" d="{small()}" fill="#1B56CC"/>'
    (hx, hy), (tx, ty) = placed([(0, 27), (0, -34)])
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
<defs>
<linearGradient id="key" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E3F1FF"/><stop offset="1" stop-color="#8FC6FF"/></linearGradient>
<radialGradient id="light"><stop offset="0" stop-color="#fff"/><stop offset=".45" stop-color="#fff" stop-opacity=".85"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
<linearGradient id="body" gradientUnits="userSpaceOnUse" x1="{num(hx)}" y1="{num(hy)}" x2="{num(tx)}" y2="{num(ty)}"><stop offset="0" stop-color="#0F3179"/><stop offset=".26" stop-color="#1E59C4"/><stop offset=".55" stop-color="#DCEBFF"/><stop offset="1" stop-color="#2A66CC"/></linearGradient>
{"" if plain else "".join(gradients)}
<clipPath id="tile"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath>
</defs>
<g clip-path="url(#tile)"><rect x="100" y="100" width="824" height="824" fill="url(#key)"/><circle cx="512" cy="500" r="470" fill="url(#light)"/></g>
<rect x="102" y="102" width="820" height="820" rx="184" fill="none" stroke="#fff" stroke-width="4" opacity=".9"/>
{bird}</svg>'''

if __name__ == "__main__":
    print({"icon": icon, "tiny": lambda: icon(plain=True), "small": small}[sys.argv[1]]())

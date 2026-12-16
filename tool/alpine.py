"""Blender 5.2: blender -b --factory-startup --python-exit-code 1 -P tool/alpine.py"""
import sys
import bmesh
from math import cos, sin, pi
from pathlib import Path
from random import Random

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import mesh, obj, bar, ball, loft, animate, TAU

kit.setup('Summit', dict(
    Snow='FFFDFA', Ice='BEDFF6', Frost='E0F4FF', Mist='B4CBEC',
    Slate='526E99', Blue='7C9BC3', Sea='2A587A', Midnight='19314A',
    Pine='086157', Green='198D7E', Timber='8F4130', Logs='BC5B33',
    Gold='FFB12D', Honey='FFE981', Cherry='FF3828', Brick='AF2131',
    Glass='65D8FD', Coal='19253A', Smoke='FFEEE0'))
kit.scene.render.fps = 10
rng = Random(42)


def box(name, p, size, color, parent=None, tilt=0):
    w, d, h = (v / 2 for v in size)
    vertices = [(x, y, z) for z in (-h, h)
                for x, y in [(-w, -d), (w, -d), (w, d), (-w, d)]]
    shape = mesh(name, vertices, kit.strips(4, 2) + [(3, 2, 1, 0), (4, 5, 6, 7)],
                 color, parent, p)
    shape.rotation_euler.y = tilt
    return shape


def surface(name, rings, colors):
    n = len(rings[0])
    faces = kit.strips(n, len(rings))
    shape = mesh(name, sum(rings, []), faces, colors[0])
    for color in colors[1:]:
        shape.data.materials.append(kit.palette[color])
    for face in shape.data.polygons:
        face.material_index = face.index // n
    return shape


# Subdivide broad surfaces to keep the painter's depth order local.
angles = [TAU * j / 36 for j in range(36)]
radii = [rng.uniform(.98, 1.02) for _ in angles]
rings = [[(r*k*cos(a), r*k*sin(a), z) for k, a in zip(radii, angles)]
         for r, z in [(1.94, -.52), (2.12, -.42), (2.14, -.23), (2.18, -.16),
                      (2.18, -.07), (2.08, 0)] + [(i*.208, 0) for i in range(9, -1, -1)]]
surface('Glacier', rings, ['Midnight', 'Sea', 'Blue', 'Ice', 'Frost'] + ['Snow']*10)
mesh('Underside', rings[0], [tuple(reversed(range(36)))], 'Sea')


def peak(x, y, radius, height, lean):
    angles = [TAU * i / 14 for i in range(14)]
    facets = [(rng.uniform(.78, 1.19), rng.uniform(.45, .76)) for _ in angles]
    rings = []
    for level in range(9):
        row = []
        for a, (scale, snowline) in zip(angles, facets):
            t = snowline * level / 5 if level <= 5 else snowline + (1-snowline)*(level-5)/3
            r = radius * scale * (1-t)**.82
            row.append((x+lean*t+r*cos(a), y+r*sin(a)*.86, -.055+(height+.055)*t))
        rings.append(row)
    surface('Ridgeline', rings, ['Slate', 'Slate', 'Blue', 'Blue', 'Blue', 'Ice', 'Frost', 'Snow'])


peak(-.93, .88, .93, 1.84, -.18)
peak(.22, .79, 1.18, 2.94, .17)
peak(1.29, .52, .77, 1.86, .12)
peak(-.64, .26, .58, 1.24, .12)


def fir(x, y, h):
    bar('Trunk', (x, y, -.04), (x, y, h*.37), h*.052, 'Timber', n=5)
    for i, (z, w) in enumerate([(.16, .26), (.37, .216), (.58, .158)]):
        for dz, radius, mat in [(0, w, 'Green' if i == 1 else 'Pine'),
                                (.105, .85*w, 'Frost')]:
            loft('Fir', [((x, y, (z+dz)*h), h*radius, h*radius),
                         ((x, y, (z+.35+dz)*h), .003, .003)], mat, n=7)


for tree in [(-1.76, .14, 1.18), (-1.51, -.38, .88), (-1.87, -.49, .61),
             (-1.36, .65, 1.33), (-.04, -.36, .74), (.43, -.55, .94),
             (.91, -.37, 1.35), (1.32, -.26, .88), (1.68, -.2, 1.12),
             (1.84, .27, .72), (1.22, -.84, .55), (-1.19, -1.22, .42),
             (1.12, -1.42, .49), (-.54, 1.52, .63), (.78, 1.4, .92)]:
    fir(*tree)

lodge = obj('Lodge', at=(-.81, -.45, 0))
lodge.rotation_euler.z = .16
for i in range(5):
    box('Wall', (0, 0, .058+i*.109), (1, .81, .111), ['Logs', 'Timber'][i % 2], lodge)
mesh('Gable', [v for y in (-.405, .405) for v in [(-.5,y,.54),(.5,y,.54),(0,y,1.04)]],
     [(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)], 'Timber', lodge)
for s in (-1, 1):
    for i in range(4):
        x = (.5+i)*.154
        # One snow slab with separate fascia instead of overlapping layers.
        box('Snow roof', (s*x, 0, 1.128-x), (.22, 1.07, .154), 'Snow', lodge, s*pi/4)
        for y in (-.547, .547):
            box('Fascia', (s*x, y, 1.073-x), (.22, .042, .081), 'Brick', lodge, s*pi/4)
    box('Frame', (.31*s, -.433, .296), (.25, .07, .275), 'Midnight', lodge)
    for j in (-1, 1):
        for k in (-1, 1):
            box('Lamplight', (.31*s+.055*j, -.476, .296+.059*k), (.09, .03, .10), 'Honey', lodge)
    box('Sill', (.31*s, -.475, .157), (.29, .105, .037), 'Snow', lodge)
box('Entry', (0, -.437, .215), (.225, .082, .44), 'Sea', lodge)
box('Glass', (0, -.492, .31), (.125, .03, .14), 'Gold', lodge)
bar('Attic', (0, -.412, .696), (0, -.46, .696), .097, 'Honey', lodge)
box('Chimney', (-.33, .12, .97), (.16, .17, .48), 'Brick', lodge)
box('Pot', (-.33, .12, 1.21), (.21, .20, .07), 'Midnight', lodge)
for i in range(5):
    puff = ball('Smoke', (0, 0, 0), (.136, .105, .124), 'Smoke', lodge, 7)

    def drift(o, t):
        u = (2*t/TAU+i/5) % 1
        o.location = (-.33-.42*u*u, .12+.04*sin(t*2), 1.24+.83*u)
        o.scale = (.001+sin(pi*u)**.8,)*3

    animate(puff, drift, ('location', 'scale'), 1)

# A second line carries the return car on a different plane.
def cable(x):
    return 2.29+.24*x+.044*x*x


for s in (-1, 1):
    x = 1.58*s
    z = cable(x)
    for i in range(8):
        box('Tower', (x, -.96, z*(i+.5)/8), (.087, .105, z/8), 'Sea')
    box('Foot', (x, -.96, .12), (.235, .24, .24), 'Slate')
    box('Crosshead', (x, -.96, z-.055), (.23, .52, .10), 'Midnight')
    box('Signal', (x, -.96, z+.025), (.125, .135, .11), 'Gold')

for lane, paint in [(-1, 'Cherry'), (1, 'Gold')]:
    y = -.96+.19*lane
    for i in range(12):
        a, b = [(j-6)*1.58/6 for j in (i, i+1)]
        bar('Cable', (a, y, cable(a)), (b, y, cable(b)), .014, 'Midnight', n=5)
    car = obj('Gondola')

    def ride(o, t):
        x = lane*1.29*cos(t)
        o.location = (x, y, cable(x))
        o.rotation_euler.y = lane*.077*cos(t)

    animate(car, ride, ('location', 'rotation_euler'), 1)
    box('Hanger', (0, 0, -.108), (.047, .043, .22), 'Midnight', car)
    box('Clamp', (0, 0, 0), (.134, .086, .067), 'Coal', car)
    box('Canopy', (0, 0, -.223), (.51, .327, .078), paint, car)
    box('Cab', (0, 0, -.355), (.464, .288, .201), 'Midnight', car)
    box('Hull', (0, 0, -.525), (.49, .315, .158), paint, car)
    box('Bumper', (0, 0, -.622), (.403, .277, .04), 'Coal', car)
    for s in (-1, 1):
        box('Side', (.236*s, 0, -.354), (.023, .207, .135), 'Glass', car)
        for j in (-1, 1):
            box('Pane', (.105*s, .148*j, -.354), (.168, .022, .14), 'Glass', car)
        box('Stripe', (0, .16*s, -.508), (.47, .014, .035), 'Honey', car)

# A tiny visitor beside the trail.
visitor = obj('Snowman', at=(.38, -1.51, 0))
ball('Coat', (0,0,.143), (.177,.157,.17), 'Frost', visitor, 9)
ball('Face', (0,0,.377), (.136,.132,.133), 'Snow', visitor, 9)
bar('Scarf', (0,0,.252), (0,0,.302), .149, 'Cherry', visitor)
bar('Hat', (0,0,.468), (0,0,.579), .103, 'Midnight', visitor)
bar('Brim', (0,0,.46), (0,0,.49), .161, 'Midnight', visitor)
for s in (-1,1):
    ball('Eye', (.053*s,-.12,.406), (.021,)*3, 'Coal', visitor, 5)
    bar('Twig', (.12*s,0,.19), (.277*s,0,.289), .016, 'Timber', visitor, 5)
loft('Carrot', [((0,-.119,.362),.041,.041),((-.06,-.252,.344),.002,.002)],
     'Gold', visitor, 6, (1,0,0))
for i in range(7):
    ball('Step', (-.732+.049*i+.018*i*i, -1.03-.147*i, .012),
         (.105,.063,.026), 'Mist', n=6)

# Localize depth sorting on the long panels behind the windows and snow.
for part in lodge.children:
    if part.name.partition('.')[0] not in {'Wall','Gable','Snow roof','Frame','Entry','Chimney'}:
        continue
    bm = bmesh.new()
    bm.from_mesh(part.data)
    edges = [e for e in bm.edges if e.calc_length() > .21]
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=6 if max(e.calc_length() for e in edges) > .7 else 2,
                              use_grid_fill=True)
    bm.to_mesh(part.data)
    bm.free()

kit.scene.frame_set(0)
kit.export_clip(kit.ROOT/'tool/lab/assets/alpine.glb', 'Summit')

"""Build the toy with blender -b --factory-startup -P tool/marbles.py."""
import sys
from pathlib import Path
from math import atan2, sin, cos, pi, tau
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import bar, ball, obj, mesh, loft, strips

kit.setup('Pinwheel', dict(
    Maple='FFC779', Birch='FFE8B3', Oak='BD603B', Walnut='713D37',
    Frost='FFFAE0', Coral='FF5442', Cherry='CF2B47', Sky='3AAFE3',
    Lake='1477A0', Ink='193858', Mint='87E7BA', Jade='19B79B',
    Pine='007574', Sun='FFB509', Lilac='9262ED', Pink='FF618E'))
kit.scene.frame_end = 180


def paint(o, colors):
    names = list(dict.fromkeys(colors))
    o.data.materials.clear()
    for c in names:
        o.data.materials.append(kit.palette[c])
    for f, c in zip(o.data.polygons, colors, strict=True):
        f.material_index = names.index(c)


def block(at, size, color, parent=None):
    vertices = [(i*size[0]/2, j*size[1]/2, k*size[2]/2)
                for k in (-1, 1) for i, j in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    return mesh('Block', vertices, strips(4, 2)+[(3, 2, 1, 0), (4, 5, 6, 7)],
                color, parent, at)


def turning(x, y, profile, colors, n=16):
    # Close the ends with triangles around the axis to limit depth sorting errors.
    vertices = [(x+r*cos(tau*i/n), y+r*sin(tau*i/n), z)
                for z, r in profile for i in range(n)]
    o = mesh('Spindle', vertices, strips(n, len(profile)), colors[0])
    paint(o, [c for c in colors for _ in range(n)])
    return o


# Elliptical lacquered music box with warm edge banding.
base = turning(0, 0, [(0, .001), (0, 3.02), (.08, 3.16), (.20, 3.16),
                      (.24, 3.16), (.36, 3.16), (.43, 3.07), (.43, 2.96),
                      (.43, 2.1), (.43, 1.05), (.43, .001)],
               ['Oak', 'Walnut', 'Lake', 'Sun', 'Maple', 'Birch',
                'Frost', 'Mint', 'Mint', 'Mint'], 48)
base.scale.y = .775


def path(a):
    return Vector((2.33*sin(a), 1.34*sin(2*a), 1.59+.79*cos(a)+.11*sin(2*a)))


# Closed sections of the wooden channel. Each rail is part of the same mesh.
section = [(-.31, -.14), (.31, -.14), (.31, .095), (.232, .095),
           (.232, 0), (-.232, 0), (-.232, .095), (-.31, .095)]
points, colors = [], []
for i in range(112):
    a = tau*i/112
    normal = Vector((-2.68*cos(2*a), 2.33*cos(a), 0)).normalized()
    points.extend(path(a)+w*normal+Vector((0, 0, h)) for w, h in section)
    trim = ['Coral', 'Sun', 'Sky', 'Jade'][i//28]
    colors.extend(['Oak', trim, 'Frost', 'Oak', 'Birch' if i % 4 else 'Maple',
                   'Oak', 'Frost', trim])
paint(mesh('Ribbon', points, strips(8, 112, True), 'Oak'), colors)
for i in range(16):
    x, y, z = path(tau*(i+.5)/16)
    bar('Pillar', (x, y, .43), (x, y, z-.14), .11, 'Maple')
    bar('Socket', (x, y, .43), (x, y, .55), .16, 'Lake')
    bar('Collar', (x, y, z-.24), (x, y, z-.14), .15, 'Oak')

# Rolling striped marbles. Yaw follows the horizontal tangent. Integrating
# distance over the curve keeps the stripe speed matched to the ball.
for i, c in enumerate(['Cherry', 'Lilac', 'Sun', 'Sky', 'Pink', 'Jade']):
    axle = obj('Tangent')
    marble = ball('Candy', (0, 0, 0), (.216,)*3, c, axle, 16)
    for name in ['Frost', 'Birch']:
        marble.data.materials.append(kit.palette[name])
    for f in marble.data.polygons:
        if abs(f.center.z) < .05:
            f.material_index = 1 if f.center.z > 0 else 2
    phase = tau*(i+.18)/6
    angles = [phase+tau*f/180 for f in range(181)]
    distances = [0]
    for a, b in zip(angles, angles[1:]):
        distances.append(distances[-1]+(path(b)-path(a)).length)
    for frame, a in enumerate(angles):
        axle.location = path(a)+Vector((0, 0, .218))
        axle.rotation_euler.z = atan2(2.68*cos(2*a), 2.33*cos(a))
        marble.rotation_euler.y = tau*round(distances[-1]/(.216*tau))*distances[frame]/distances[-1]
        axle.keyframe_insert('location', frame=frame)
        axle.keyframe_insert('rotation_euler', frame=frame)
        marble.keyframe_insert('rotation_euler', frame=frame)

# Turned windmill and four painted sails.
x = -1.64
turning(x, 0, [(.43, .01), (.43, .46), (.63, .46), (.67, .44),
               (1.6, .38), (1.76, .37), (2.58, .32), (2.7, .32),
               (2.72, .48), (2.82, .48), (3.43, .026)],
        ['Oak', 'Lake', 'Sky', 'Frost', 'Sun', 'Frost', 'Lake', 'Oak', 'Cherry', 'Coral'])
ball('Finial', (x, 0, 3.45), (.09,)*3, 'Sun')
for z, depth in [(1.31, .4), (2.09, .36)]:
    block((x, -depth, z), (.19, .065, .27), 'Lake')
    block((x, -depth-.04, z), (.11, .035, .18), 'Sun')
bar('Shaft', (x, -.64, 2.72), (x, 0, 2.72), .09, 'Walnut')
rotor = obj('Rotor', at=(x, -.57, 2.72))
for f in range(0, 181, 3):
    rotor.rotation_euler.y = tau*f/90+.5
    rotor.keyframe_insert('rotation_euler', frame=f)
for i in range(4):
    sail = obj('Sail', parent=rotor)
    sail.rotation_euler.y = i*pi/2
    block((0, 0, .51), (.062, .07, .94), 'Oak', sail)
    block((.127, 0, .61), (.2, .05, .49), 'Frost', sail)
    block((.127, 0, .918), (.2, .05, .126), 'Sun', sail)
    for k in range(3):
        block((.127, -.031, .45+.16*k), (.20, .02, .024), 'Maple', sail)
ball('Hub', (x, -.65, 2.72), (.16, .11, .16), 'Cherry', n=12)
ball('Pin', (x, -.743, 2.72), (.071, .042, .071), 'Sun')


def fir(x, y, h):
    bar('Trunk', (x, y, .43), (x, y, .43+h*.36), .06, 'Oak')
    for i, c in enumerate(['Pine', 'Jade', 'Mint']):
        z = .43+h*(.22+.19*i)
        turning(x, y, [(z, .001), (z, h*(.22-.025*i)), (z+.4*h, .003)], [c, c], 8)


fir(1.23, .43, 1.78)
fir(1.8, .37, 1.21)
fir(-.97, .48, 1.34)
fir(.33, 1.48, 1.1)
fir(-.33, 1.32, .87)
fir(-.19, -1.43, .64)
fir(.24, -1.6, .85)
house = obj('Cottage', at=(1.5, -.22, .43))
house.rotation_euler.z = -.29
block((0, 0, .34), (.79, .62, .68), 'Birch', house)
mesh('Gable', [(-.395, y, .68) for y in (-.31,.31)]+
     [(.395, y, .68) for y in (-.31,.31)]+[(0, y, 1.07) for y in (-.31,.31)],
     [(0, 2, 4), (1, 5, 3)], 'Birch', house)
for s in (-1, 1):
    block((s*.233, 0, .838), (.664, .78, .108), 'Coral', house).rotation_euler.y = s*pi/4
    block((s*.246, -.319, .41), (.147, .046, .21), 'Lake', house)
    block((s*.246, -.351, .41), (.09, .021, .14), 'Sun', house)
block((0, -.32, .22), (.196, .072, .44), 'Cherry', house)
block((.25, .1, .94), (.128, .128, .41), 'Oak', house)
block((.25, .1, 1.15), (.176, .176, .069), 'Frost', house)
kit.scene.frame_set(0)
kit.export_clip(kit.ROOT/'tool/lab/assets/marbles.glb', 'Pinwheel')

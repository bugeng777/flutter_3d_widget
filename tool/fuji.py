"""Build the two dusk dioramas: python3 tool/fuji.py (standard library only).

Coordinates are in thousandths of a viewport, +Y up and +Z toward the eye.
Keep authored coordinates when loading. Painted face colors bake the warm
interior, blue skylight and sunset into the meshes without texture lookups.
"""
import json
import math as m
import random
import struct
from collections import defaultdict
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[1] / 'example' / 'assets'
parts = defaultdict(list)


def mix(a, b, t):
    t = min(1, max(0, t))
    return ''.join(f'{round(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t):02x}'
                   for i in (0, 2, 4))


def face(color, *points):
    for i in range(1, len(points)-1):
        p, q, r = points[0], points[i], points[i+1]
        if (q[0]-p[0])*(r[1]-p[1]) < (r[0]-p[0])*(q[1]-p[1]):
            q, r = r, q
        parts[color].extend([p, q, r])


def export(name, eye, *, indexed=False):
    data = bytearray()
    glb = dict(asset={'version': '2.0'}, scene=0, scenes=[{'nodes': [0]}],
               nodes=[{'mesh': 0, 'name': name}], meshes=[{'primitives': []}],
               materials=[], accessors=[], bufferViews=[])
    for i, (color, verts) in enumerate(parts.items()):
        rgb = [(v/255)**2.2 for v in bytes.fromhex(color)]
        glb['materials'].append(dict(name='Ink'+color, pbrMetallicRoughness={
            'baseColorFactor': rgb+[1], 'metallicFactor': 0}))
        attr = len(glb['accessors'])
        primitive = dict(attributes={'POSITION': attr}, material=i)
        glb['meshes'][0]['primitives'].append(primitive)
        if indexed:
            # Reuse vertices within a primitive. Material seams share positions.
            table = {p: j for j, p in enumerate(dict.fromkeys(verts))}
            indices = [table[p] for p in verts]
            verts = list(table)
        glb['bufferViews'].append(dict(buffer=0, byteOffset=len(data), byteLength=12*len(verts)))
        xyz = [(x*.0053, .4+(y-eye)*.0053, z*.0053) for x, y, z in verts]
        glb['accessors'].append(dict(bufferView=attr, componentType=5126, count=len(xyz),
            type='VEC3', min=list(map(min, zip(*xyz))), max=list(map(max, zip(*xyz)))))
        for p in xyz:
            data.extend(struct.pack('<fff', *p))
        if indexed:
            primitive['indices'] = attr + 1
            glb['bufferViews'].append(dict(buffer=0, byteOffset=len(data), byteLength=2*len(indices)))
            glb['accessors'].append(dict(bufferView=attr+1, componentType=5123,
                                         count=len(indices), type='SCALAR'))
            data.extend(struct.pack(f'<{len(indices)}H', *indices))
            data.extend(bytes(-len(data) % 4))
    glb['buffers'] = [dict(byteLength=len(data))]
    doc = json.dumps(glb, separators=(',', ':')).encode()
    doc += b' ' * (-len(doc) % 4)
    out = struct.pack('<4s4I', b'glTF', 2, 28+len(doc)+len(data), len(doc), 0x4E4F534A)
    out += doc + struct.pack('<II', len(data), 0x004E4942) + data
    (ASSETS / (name+'.glb')).write_bytes(out)
    print(name, sum(map(len, parts.values()))//3, 'triangles', len(out), 'bytes')
    parts.clear()


def mountain():
    # Build the entire volcano around the Y axis. Preserve the winding of the
    # rings, including surfaces facing away from the initial camera.
    rng = random.Random(827)
    n = 160
    angles = [m.tau*i/n for i in range(n)]
    ridges = [m.sin(17*a)*.39 + m.sin(37*a)*.25 + rng.uniform(-.46,.46)
              for a in angles]
    snow = [mix('737ba4', 'ffe6d9', i/12) for i in range(13)]
    blush = [mix('ca879d', 'ffe0ca', i/12) for i in range(13)]
    rock = [mix('222542', '766e96', i/15) for i in range(16)]

    def ring(radius, height, relief, roughness):
        row = []
        for i, a in enumerate(angles):
            r = radius*(1 + relief*ridges[i] + .018*m.sin(5*a))
            y = height + roughness*(ridges[i]+.6*m.sin(8*a))
            row.append((r*m.sin(a), y, r*m.cos(a)))
        return row

    # Follow the surface from the crater floor, over the broken rim, down
    # the outer slope and around the skirt. Each boundary edge is shared.
    floor = ring(16, 367, .04, 1)
    rows = [floor, ring(34, 393, .07, 4), ring(46, 398, .09, 5)]
    for j in range(1, 24):
        t = j/23
        row = []
        for i, a in enumerate(angles):
            u = t + rng.uniform(-.009,.009)
            ridge = ridges[i] + .19*m.sin(11*u+17*a)
            r = (46+789*u**.96)*(1+.058*ridge+.018*m.sin(5*a))
            y = 398-493*u**.72 + (4+13*t)*ridge + 3*m.sin(8*a)
            row.append((r*m.sin(a),y,r*m.cos(a)))
        rows.append(row)
    rows.append(ring(855, -142, .024, 0))

    for level, (upper, lower) in enumerate(zip(rows, rows[1:])):
        t = (level-1)/23
        for i, a in enumerate(angles):
            k = (i+1) % n
            slope = m.sin(a)*.39 + (ridges[i]-ridges[k])*.48
            sun = max(0,min(1,.48+slope+rng.uniform(-.09,.09)))
            edge = .19+.09*ridges[i]+.05*m.sin(19*a)+rng.uniform(-.04,.04)
            for tri in [(upper[i],lower[i],lower[k]), (upper[i],lower[k],upper[k])]:
                if level == 0:
                    color = rock[round(4*sun)]
                elif t < edge+rng.uniform(-.035,.035) or t < .07:
                    palette = blush if m.sin(a) > .04 and sun > .48 else snow
                    color = palette[round(sun*12)]
                else:
                    color = rock[max(0,min(15,round(11*sun+4-13*t)))]
                parts[color].extend(tri)
    for i in range(n):
        k = (i+1) % n
        parts[rock[1]].extend(((0,367,0),floor[i],floor[k]))
        parts[rock[0]].extend(((0,-142,0),rows[-1][k],rows[-1][i]))
    export('fuji',0,indexed=True)


def tile(c,x,y,w,h,z):
    count = m.ceil(w/19)
    for j in range(count):
        a,b = x+w*j/count,x+w*(j+1)/count
        face(c,(a,y,z),(b,y,z),(b,y+h,z),(a,y+h,z))


def slab(c,x,y,w,h,z,d,side='424260',top='85829a'):
    # Split wide panels to keep depth sorting local at oblique angles.
    steps = max(1, int(w/19))
    for j in range(steps):
        l = x + j*w/steps
        r = x + (j+1)*w/steps
        tile(c,l,y,r-l+.04,h,z)
        for b,col in [(y+h,top),(y,'35314b')]:
            p = [(l,b,z),(r,b,z),(r,b,z-d),(l,b,z-d)]
            face(col,*(p if b==y+h else p[::-1]))
    for a in [x,x+w]:
        p = [(a,y,z),(a,y,z-d),(a,y+h,z-d),(a,y+h,z)]
        face(side,*(p if a==x+w else p[::-1]))


def stroke(c,x,y,dx,dy,w,z):
    h = w/2/m.hypot(dx,dy)
    a,b = -dy*h, dx*h
    face(c,(x+a,y+b,z),(x-a,y-b,z),(x+dx-a,y+dy-b,z),(x+dx+a,y+dy+b,z))


def logo(x,y,s,z):
    for a,b,d,e in [(-13,0,12,10),(-1,10,14,-10)]:
        stroke('1742bd',x+a*s,y+b*s,d*s,e*s,4.3*s,z)
    face('ff653c',(x-9*s,y-2*s,z),(x+9*s,y-2*s,z),(x,y-10*s,z))


def sign(x,y,z):
    # Custom strokes for ソラマート, with a mountain and sun mark.
    logo(x+19,y+16,1.08,z)
    letters = [[(0,8,4,-8),(15,8,-4,-12),(11,-4,-10,-6)],
               [(1,8,14,0),(-1,2,18,0),(16,2,-4,-8),(12,-6,-10,-4)],
               [(-1,6,18,0),(17,6,-9,-11),(3,0,10,-11)],
               [(0,0,17,0)],[(3,10,0,-21),(3,4,13,-6)]]
    for i,letter in enumerate(letters):
        for a,b,d,e in letter:
            stroke('1637a8',x+42+24*i+a,y+16+b,d,e,3.8,z)


goods = ['d94239','ffc551','478eb9','ffecd1','7d995b','f18546','813548','4c516f']
white = 'fffce9'
metal = '31344a'


# Preserve the shelf stock from the original shared random stream. Future
# changes to mountain topology must not reshuffle the store's products.
rng = random.Random(827)
for _ in range(27732):
    rng.random()


def shelves(x,y,w,rows,z,n):
    for j in range(rows):
        h = y+j*17
        tile('534654',x,h,w,14,z)
        for i in range(n):
            a = x+i*w/n
            k = rng.randint(7,13)
            tile(rng.choice(goods),a,h,w/n-1,k,z+1)
            tile('fff3d1',a,h+3,w/n-1,2,z+2)
        tile('d3a67f',x,h-2,w,3,z+3)
        tile(white,x,h-1,w,1.5,z+4)


def vend(x,c):
    slab(c,x,5,47,100,52,30)
    tile(white,x+2,46,43,54,53)
    shelves(x+4,53,39,3,54,8)
    tile(metal,x+7,12,31,10,55)
    tile('181f40',x+26,28,16,14,55)
    tile('7cffff',x+28,37,8,2,56)
    tile(white,x+5,34,16,5,56)


def car(x,z,van):
    # Tapered body shells, glass, lamp clusters, plates and mirrors.
    w = 48 if van else 57
    h = 104 if van else 77
    base,shade,trim = ('e4d9ce','8d8997','bdb6b7') if van else ('495582','212541','323956')
    def panel(y,l,r,b,t,d,depth,c):
        face(c,(x-l,y,z+d),(x+l,y,z+d),(x+r,t,z+depth),(x-r,t,z+depth))
        for side in [-1,1]:
            a = x+side*l
            e = x+side*r
            face(b,(a,y,z+d),(e,t,z+depth),(e,t,z-94),(a,y,z-94))
    for a in [-w+3,w-13]:
        slab('111224',x+a,0,16,26,z,70)
    panel(8,w-4,w+2,shade,18,3,6,trim)
    panel(18,w+2,w,shade,39,6,3,base)
    panel(39,w,w-4,trim,46,3,-10,base)
    panel(46,w-4,w-11,'191d35',h-5,-10,-36,'21243c')
    panel(h-5,w-11,w-14,shade,h,-36,-40,base)
    for s in [-1,1]:
        stroke(trim,x+s*(w-4),46,-s*7,h-50,4,z-9)
        slab(trim,x+s*(w+4)-6,47,13,6,z-5,6)
        a = x+s*(w-11)
        if van:
            tile('931932',a-5,21,10,26,z+7)
            tile('ff634a',a-3,26,5,20,z+8)
        else:
            stroke('a2bbfd',a-10,34-3*s,20,6*s,9,z+7)
            stroke('fffefd',a-9,34-3*s,18,6*s,5,z+8)
    tile(metal,x-24,17,48,12,z+8)
    tile('ffc748' if van else white,x-10,16,20,11,z+9)
    tile(shade,x-6,21,12,2,z+10)
    if van:
        tile('ff4938',x-15,h-7,30,3,z-32)


def store():
    # Light panels and fittings sit at separate depths in front of the shop.
    slab('62627a',-466,-4,854,10,72,125)
    slab('aaa3ad',-421,6,776,244,-104,170)
    tile('fff4d9',-337,12,656,157,-88)
    for j in range(3):
        for i in range(8):
            tile(white,-318+i*79,143+10*j,54,5,-74+j*18)
    for i in range(7):
        x = -324+i*91
        shelves(x,18,87,5,-66,11)
        tile('31485c',x+6,117,54,15,-50)
        tile(white,x+11,121,32,4,-49)
    for i in range(5):
        x = [-310,-224,-131,-43,226][i]
        slab('d4b489',x,7,75,16,-26,16)
        shelves(x,24,75,3,-23,9)
    for i in range(18):
        tile('c1b6b2',-422,9+i*10,88,9,-3)
        tile('b8aca6',306,9+i*10,49,9,-3)
    for x in range(-333,308,80):
        slab(metal,x,6,5,180,4,14)
        tile('a6a2aa',x,6,1.5,178,5)
    for h in (8,78,139,169):
        tile('4c4551',-333,h,641,4,6)
    for x in (68,116,164):
        slab('373243',x,6,6,134,11,9)
    for x in (76,124):
        tile('ffd680',x,69,36,4,12)
        tile('fff3bb',x+8,86,19,7,12)
    for x,col in [(-294,'e94c3a'),(-180,'f5b122'),(-84,'007095'),(183,'e25840')]:
        tile(white,x,80,35,49,12)
        tile(col,x+2,82,31,39,13)
        tile(white,x+6,110,22,3,14)
        tile('ffdb8f',x+6,91,20,12,14)
    slab('272539',-432,172,798,10,49,181)
    slab('ffebcf',-432,182,798,65,51,185)
    for y,h,c in [(185,4,'ff6335'),(196,36,'2046c7'),(232,6,'4072ff'),(244,5,'c4c6db')]:
        tile(c,-432,y,798,h,54)
    slab('34344f',-434,249,802,6,52,186)
    slab('fffdf4',-119,184,178,58,59,6)
    sign(-110,198,62)
    for i in range(10):
        tile(white,-413+i*82,170,37,5,53)
    for i,c in enumerate(['bd2631','195bcb','f0e9df']):
        vend(-426+51*i,c)
    for i,c in enumerate(['cc513c','387ac0','559756']):
        x = 225+i*28
        slab('646077',x,5,26,52,50,20)
        tile(c,x,46,26,11,52)
        tile(metal,x+6,48,14,6,53)
        tile('efe1d0',x+5,26,16,12,53)
    # Pole sign beyond the forecourt.
    slab(metal,378,0,10,332,85,10)
    slab('fffae5',343,269,80,87,90,12)
    tile('2f51d5',343,273,80,16,92)
    tile('ff5b2a',343,290,80,4,92)
    logo(383,324,2.1,93)
    slab('ece4d6',351,236,64,29,90,14)
    for x in (356,368,380,392):
        tile('d54934',x,244,6,14,91)
    car(-310,208,False)
    car(252,241,True)
    export('sora',90)


if __name__ == '__main__':
    mountain()
    store()

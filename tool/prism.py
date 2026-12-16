"""Folded light / 03. Run blender -b --factory-startup --python-exit-code 1 -P tool/prism.py"""
from math import cos, sin, pi
from pathlib import Path
from random import Random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import mesh, obj, bar, loft, animate, strips, TAU

kit.setup('Signal', dict(Chalk='F5F7FA', Ash='C5CBD1', Flint='8E949D',
                         Slate='515257', Carbon='202125', Alloy='777D81',
                         Flare='E5EAF2', Ember='C12531', Sun='FF3943',
                         Glass='A8B8CB', Frost='F8FCFF'))
kit.scene.render.fps = 10
rng = Random(421)


def box(name, pos, size, mat, parent=None, angle=0):
    x, y, z = [v/2 for v in size]
    verts = [(a, b, c) for c in (-z, z) for a, b in [(-x,-y),(x,-y),(x,y),(-x,y)]]
    piece = mesh(name, verts, strips(4, 2)+[(3,2,1,0),(4,5,6,7)], mat, parent, pos)
    piece.rotation_euler.y = angle
    return piece


def painted(part, names, indices):
    for k in names[1:]:
        part.data.materials.append(kit.palette[k])
    for f, index in zip(part.data.polygons, indices):
        f.material_index = index


# Offset stepped contours with fine triangular caps for local depth sorting.
def mesa(x, y, width, depth, levels, n):
    angles = [TAU*i/n for i in range(n)]
    outline = [(width*cos(a)*rng.uniform(.91,1.08), depth*sin(a)*rng.uniform(.93,1.07))
               for a in angles]
    rows = []
    colors = []
    for z, radius, mat in levels:
        rows.append([(x+u*radius,y+v*radius,z) for u,v in outline])
        if mat:
            colors.append(mat)
    count = max(2, round(width*radius/.18))
    for k in range(count-1, 0, -1):
        rows.append([(x+u*radius*k/count,y+v*radius*k/count,z) for u,v in outline])
        colors.append('Chalk')
    base = n*(len(rows)-1)
    faces = strips(n, len(rows))+[(base+i,base+(i+1)%n,base+n) for i in range(n)]
    faces += [tuple(reversed(range(n)))]
    part = mesh('Strata',sum(rows,[])+[(x,y,z)],faces,'Chalk')
    mats = ['Chalk','Ash','Flint','Slate','Carbon','Flare']
    painted(part,mats,[mats.index(c) for c in colors for _ in angles]+[0]*n+[3])


mesa(0,0,2.33,1.95,[(-.61,.77,None),(-.52,.93,'Slate'),(-.36,.96,'Flint'),
                     (-.33,.96,'Carbon'),(-.24,1,'Ash'),(-.1,.99,'Flint'),
                     (-.07,.97,'Ash'),(0,.97,'Chalk')],40)
for x,y,w,d,h in [(-1.33,.52,.88,.63,.65),(-1.18,.89,.65,.56,1.08),
                  (-1.85,.11,.39,.4,.41),(1.32,.59,.82,.66,.36),
                  (1.58,.76,.42,.5,.69),(-1.72,-.63,.38,.38,.15),
                  (.04,1.24,.82,.49,.38),(.2,.42,.95,.86,.18)]:
    mesa(x,y,w,d,[(-.09,1,None),(.38*h,.94,'Ash'),(.44*h,.9,'Flint'),
                  (.48*h,.89,'Chalk'),(.53*h,.8,'Ash'),(.89*h,.79,'Ash'),
                  (h,.73,'Chalk')],12)

# Twin outriggers cradle the focus assembly.
mast = obj('Solstice',at=(.2,.42,0))
for z,r,m in [(.2,.75,'Slate'),(.29,.62,'Ash'),(.38,.58,'Carbon'),(.46,.52,'Flare')]:
    bar('Pedestal',(0,0,z-.05),(0,0,z+.05),r,m,mast,16)
for s in (-1,1):
    for y in (-.195,.195):
        for j in range(6):
            x = s*(.286+.117*j)
            z = .53+.174*j
            box('Fork',(x,y,z),(.144,.147,.217),'Carbon',mast,s*.59)
            box('Ceramic',(x,y*1.43,z),(.16,.045,.192),
                'Flare' if j==4 else 'Chalk',mast,s*.59)
    bar('Bearing',(s*.9,-.31,1.46),(s*.9,.31,1.46),.135,'Slate',mast,12)
    bar('Pin',(s*.9,-.33,1.46),(s*.9,-.309,1.46),.074,'Flare',mast,10)
    bar('Brace',(s*.23,.37,.38),(s*.91,.18,1.41),.052,'Alloy',mast,6)
    bar('Baffle',(s*.26,0,.51),(s*.26,0,1.14),.065,'Slate',mast,6)

focus = obj('Collector',parent=mast,at=(0,0,2.34))
focus.rotation_euler.x = -.21
rotor = obj('Escapement',parent=focus)


def drive(o,t):
    o.rotation_euler.y = t


animate(rotor,drive)


def arc(parent,r,w,d,y,a,b,n,mat):
    vertices = []
    for i in range(n+1):
        t = a+(b-a)*i/n
        vertices += [(u*cos(t),v,u*sin(t)) for u,v in
                     [(r-w,y-d),(r+w,y-d),(r+w,y+d),(r-w,y+d)]]
    k = n*4
    mesh('Halo',vertices,strips(4,n+1)+[(3,2,1,0),(k,k+1,k+2,k+3)],mat,parent)


arc(focus,1.12,.083,.125,0,0,TAU,64,'Carbon')
arc(focus,1.08,.018,.019,-.137,0,TAU,64,'Flare')
arc(focus,1.274,.018,.024,.033,0,TAU,64,'Slate')
arc(rotor,.857,.031,.041,0,0,TAU,56,'Carbon')
for i in range(16):
    a = TAU*i/16
    arc(focus,1.17,.066,.046,-.14,a+.02,a+.367,4,
        'Flare' if i%5==1 else 'Ash' if i%4 else 'Alloy')
    for j in range(3):
        t = a+j*TAU/48
        box('Index',(1.246*cos(t),0,1.246*sin(t)),(.143 if j==0 else .058,.15,.042),
            'Carbon' if j==0 else 'Alloy',focus,-t)
    if i%2==0:
        arc(rotor,.87,.08,.091,0,a,a+.43,5,'Slate')
        arc(rotor,.827,.022,.018,-.095,a,a+.3,4,'Flare' if i%4 else 'Chalk')
        box('Lens',(.733*cos(a),0,.733*sin(a)),(.17,.108,.082),'Carbon',rotor,-a)
        box('Tip',(.64*cos(a),0,.64*sin(a)),(.065,.078,.052),'Sun',rotor,-a)

crystal = loft('Prism',[((0,0,z),r,r) for z,r in [(-.61,0),(-.16,.25),(.21,.25),(.61,0)]],
               'Flare',focus,6)
painted(crystal,['Flare','Sun','Ember'],[2,0,2,0,2,0,0,1,0,2,0,2,1,0,1,0,1,0])


def float_prism(o,t):
    o.rotation_euler.z = -t
    o.location.z = .075*sin(2*t)
    o.rotation_euler.y = .2*sin(t)


animate(crystal,float_prism,('location','rotation_euler'))
# Parabolic field of primary and secondary reflectors.
for r,n in [(1.28,8),(1.94,12)]:
    for i in range(n):
        a = 2.06*((i+.5)/n-.5)
        p = obj('Heliostat',at=(r*sin(a),.36-r*cos(a),0))
        p.rotation_euler.z = a
        bar('Pivot',(0,0,0),(0,0,.22),.036,'Carbon',p,6)
        m = obj('Gimbal',parent=p,at=(0,0,.23))
        m.rotation_euler.x = .28 + .16*cos(2*a)
        box('Mirror',(0,0,0),(.293,.263,.034),'Slate',m)
        for side in (-1,1):
            box('Mirror',(.072*side,0,.026),(.13,.237,.018),
                'Glass' if (i+side)%3 else 'Frost',m)

for x,y,z in [(-1.37,.45,.65),(1.3,.39,.36),(-1.43,-.12,0),(1.78,-.22,0)]:
    station = obj('Station',at=(x,y,z))
    station.scale.z = {1.3:.78,1.78:.63,-1.37:1.14,-1.43:.62}[x]
    for h,width,mat in [(.13,.26,'Ash'),(.31,.1,'Carbon'),(.39,.065,'Chalk')]:
        box('Habitat',(0,0,h),(.48,.38,width),mat,station)
    box('Relay',(-.13,0,.48),(.16,.33,.116),'Flare',station)
    for i in range(3):
        box('Vent',(.09,.075*(i-1),.44),(.14,.04,.04),'Slate',station)
    bar('Mast',(-.15,0,.52),(-.15,0,.92),.017,'Carbon',station,5)
    bar('Beacon',(-.15,0,.92),(-.15,0,1.01),.027,'Flare',station,5)

kit.scene.frame_set(0)
kit.export_clip(kit.ROOT/'example/assets/prism.glb','Signal')

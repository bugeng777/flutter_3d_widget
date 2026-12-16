"""Blender 5.2 • blender -b --factory-startup --python-exit-code 1 -P tool/harbor.py"""
import sys
from pathlib import Path
from math import sin, cos, pi, tau
from random import Random

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import obj, mesh, bar, ball, loft, animate, ROOT

kit.setup('Tide', dict(
    Ink='1A354C', Slate='465874', Stone='758298', Shell='FFE8BD',
    White='FFFFF4', Rope='B67041', Oak='ECAF65', Brick='AF3444',
    Coral='FF4938', Gold='FFAE1F', glow='FFDE57', Surf='C3FFF7',
    Deep='12548B', Blue='0C89B8', Pool='13C2D0', Teal='0DBAC0', Reef='50E3CC',
    Grass='9FCE47', Pine='107063', Leaf='37AA65'))
kit.scene.render.fps = 10  # 60 intervals, linear interpolation in the viewer
rng = Random(54)


def block(name, xyz, size, mat, parent=None):
    x, y, z = (k/2 for k in size)
    vertices = [(a*x, b*y, c*z) for c in (-1, 1)
                for a, b in ((-1,-1), (1,-1), (1,1), (-1,1))]
    return mesh(name, vertices, kit.strips(4,2)+[(3,2,1,0),(4,5,6,7)], mat, parent, xyz)


def lathe(name, parent, rows, n=16, lid=True):
    """Banded profile with a fan base and optional lid."""
    verts = [(r*cos(tau*i/n), r*sin(tau*i/n), z)
             for z,r,_ in rows for i in range(n)]
    top = len(verts)-n
    verts.extend([(0,0,rows[k][0]) for k in (0,-1)])
    faces = kit.strips(n,len(rows))
    faces += [(len(verts)-2, (i+1)%n, i) for i in range(n)]
    if lid:
        faces += [(len(verts)-1, top+i, top+(i+1)%n) for i in range(n)]
    body = mesh(name, verts, faces, rows[0][2], parent)
    for _,_,m in rows[1:]:
        body.data.materials.append(kit.palette[m])
    for f in body.data.polygons:
        f.material_index = f.index//n if f.index < top else (0 if f.index < top+n else len(rows)-1)
    return body


# Slice through the bay. Tessellate the water to keep shallow details visible.
sea = obj('Swell')
animate(sea, lambda o,t: setattr(o.location, 'z', .027*sin(3*t)), ('location',))
N = 52
lathe('Ocean cutaway', sea, [(-.54,2.82,'Deep'),(-.46,2.96,'Blue'),
                            (-.22,3,'Teal'),(-.052,3,'Pool')], N, lid=False)
verts = []
for j in range(12):
    for i in range(N):
        a = tau*(i+.47*(j%2))/N
        radius = .25*(12-j)
        verts.append((radius*cos(a),radius*sin(a),-.052 if not j else rng.uniform(-.02,.029)))
faces = kit.strips(N,12)
verts.append((0,0,0))
faces += [(11*N+i,11*N+(i+1)%N,12*N) for i in range(N)]
water = mesh('Lagoon', verts, faces, 'Pool', sea)
for m in ('Teal','Reef'):
    water.data.materials.append(kit.palette[m])
for f in water.data.polygons:
    f.material_index = rng.choice([0,0,1,0,1,0,2] if f.index < N*5 else [0,2,2,2])

for i in range(34):
    a = i*2.4
    radius = rng.uniform(2.16,2.79)
    wave = obj('Ripple', parent=sea, at=(radius*cos(a),radius*sin(a),.085))
    wave.rotation_euler.z = a+pi/2
    animate(wave, lambda o,t: setattr(o.scale,'x',.91+.62*sin(4*t+a)), ('scale',), 3)
    ball('Whitecap', (0,0,0), (.14,.037,.028), 'Surf', wave, 5)

# Rocky outcrop, meadows and the keeper's house.
hill = obj('Headland', at=(0,.51,0))
lathe('Shore', hill, [(-.1,1.73,'Slate'),(.35,1.65,'Stone'),(.59,1.56,'Leaf'),
                       (.68,1.58,'Grass'),(.73,1.49,'Grass')], 22).scale.y = .81
for i in range(27):
    a = tau*i/27
    x,y = 1.6*cos(a),1.29*sin(a)
    h = rng.uniform(.27,.55)
    ball('Basalt', (x,y,h*.38), (.33,.34,h), rng.choice(['Slate','Stone','Slate']), hill, 6, .24)
    if i%2:
        ball('Pebble', (1.25*x,1.31*y,.02), (.29,.25,.27), 'Stone', hill, 5)
for x,y,h in [(-1.21,.14,1.05),(-1.1,-.38,.69),(-.77,.6,.91),(.94,.62,1.35),
              (1.34,.16,.73),(.4,.85,.84),(-.02,-.62,.55)]:
    tree = obj('Maritime pine', parent=hill, at=(x,y,.71))
    tree.scale = (h,h,h)
    bar('Trunk',(0,0,0),(0,0,.45),.048,'Rope',tree,5)
    lathe('Crown',tree,[(.17,.248,'Pine'),(.48,.126,'Leaf'),(.48,.214,'Leaf'),
                       (.71,.095,'Pine'),(.71,.15,'Pine'),(1,.005,'Pine')],7)
house = obj('Keeper cottage',parent=hill,at=(.69,-.32,.73))
house.rotation_euler.z = .22
block('Limewash',(0,0,.3),(.76,.84,.6),'Shell',house)
for s in (-1,1):
    for y in (-.42,.42):
        mesh('Gable', [(0,y,.58),(s*.39,y,.58),(0,y,.98)],
             [(0,1,2) if y*s<0 else (2,1,0)],'Shell',house)
    block('Roof',(.245*s,0,.757),(.71,1.05,.1),'Brick',house).rotation_euler.y = s*.79
    for y in (-.21,.18):
        block('Window',(s*.39,y,.35),(.05,.18,.22),'Ink',house)
block('Chimney',(.21,.22,.94),(.14,.15,.47),'White',house)
block('Door',(0,-.446,.21),(.23,.066,.42),'Ink',house)
bar('Porthole',(0,-.47,.67),(0,-.41,.67),.086,'Blue',house)
block('Canopy',(0,-.53,.48),(.36,.29,.056),'Coral',house).rotation_euler.x=.23

tower = obj('Signal point',parent=hill,at=(-.44,-.12,.72))
lathe('Beacon',tower,[(0,.59,'Slate'),(.15,.59,'Ink'),(.21,.51,'White'),
                      (.55,.48,'White'),(.79,.46,'Coral'),(1.31,.417,'White'),
                      (1.82,.37,'Coral'),(2.25,.338,'Ink'),(2.37,.542,'Ink'),
                      (2.47,.542,'White'),(2.5,.349,'glow'),(2.89,.349,'Ink'),
                      (2.96,.42,'Coral'),(3,.46,'Coral'),(3.26,.064,'Gold')],20)
for i in range(12):
    a = tau*i/12
    b = a + tau/12
    bar('Railing',(.5*cos(a),.5*sin(a),2.45),(.5*cos(a),.5*sin(a),2.72),.019,'Ink',tower,5)
    bar('Rail',(.5*cos(a),.5*sin(a),2.72),(.5*cos(b),.5*sin(b),2.72),.018,'Ink',tower,5)
    if i%2:
        bar('Glazing',(.35*cos(a),.35*sin(a),2.45),(.35*cos(a),.35*sin(a),2.93),.027,'Ink',tower,5)
for j in range(4):
    side = obj('Facade',parent=tower)
    side.rotation_euler.z = j*pi/2
    block('Shutter',(0,-.432,1.58),(.136,.087,.257),'Ink',side).rotation_euler.x=-.09
    block('Sill',(0,-.46,1.44),(.196,.12,.045),'Stone',side)
block('Gate',(0,-.521,.431),(.24,.096,.47),'Ink',tower)
bar('Pole',(0,0,3.2),(0,0,3.67),.023,'Ink',tower)
ball('Finial',(0,0,3.31),(.082,)*3,'Gold',tower,7)
flag = obj('Pennant',parent=tower,at=(0,0,3.65))
animate(flag,lambda o,t:setattr(o.rotation_euler,'z',.32*sin(6*t)))
mesh('Bunting',[(0,0,0),(-.51,0,-.103),(0,0,-.209)],[(0,1,2),(2,1,0)],'Coral',flag)

# A timber jetty and a wind-driven day boat.
for s in (-1,1):
    block('Stringer',(.95+s*.19,-1.47,.24),(.085,1.52,.11),'Rope')
    for y in (-1.13,-2.12):
        bar('Mooring',(.95+s*.31,y,-.1),(.95+s*.31,y,.51),.063,'Rope')
        bar('Cap',(.95+s*.31,y,.48),(.95+s*.31,y,.56),.067,'White')
for i in range(10):
    block('Plank',(.95,-.77-i*.156,.34),(.59,.14,.085),'Oak' if i%3 else 'Rope')
boat = obj('Rocking',parent=sea,at=(-.76,-1.87,.062))
def rock(o,t):
    o.rotation_euler=(.13*sin(3*t),.097*cos(4*t),.23+.095*sin(t))
    o.location.x=-.76+.27*sin(t)
    o.location.z=.068+.045*cos(3*t)
animate(boat,rock,('location','rotation_euler'))
lathe('Hull',boat,[(-.139,.37,'Ink'),(.04,.572,'Coral'),(.16,.66,'White'),
                   (.21,.66,'Oak')],12).scale.y=.423
bar('Mast',(0,0,.21),(0,0,1.31),.022,'Ink',boat)
for s in (-1,1):
    x = s*(.58 if s<0 else .5)
    z = 1.25 if s<0 else 1.09
    verts = [(.045*s,0,.31),(x,0,.31),(.045*s,0,z),(.19*s,-.135,.54)]
    faces = [(0,1,3),(1,2,3),(2,0,3)]
    mesh('Sail',verts,faces+[f[::-1] for f in faces],'Gold' if s<0 else 'White',boat)
ball('Masthead',(0,0,1.31),(.048,)*3,'Coral',boat,6)

flock = obj('Thermal')
animate(flock,lambda o,t:setattr(o.rotation_euler,'z',t))
for i,(a,r,z) in enumerate([(-.88,1.77,3.66),(-1.39,2.09,3.46),(-1.57,1.58,3.22)]):
    gull = obj('Tern',parent=flock,at=(r*cos(a),r*sin(a),z))
    gull.rotation_euler.z = a+pi/2
    animate(gull,lambda o,t:setattr(o.location,'z',z+.19*sin(2*t+i)),('location',))
    ball('Bird',(0,0,0),(.139,.057,.057),'White',gull,6)
    bar('Bill',(.11,0,0),(.196,0,0),.024,'Gold',gull,4)
    for s in (-1,1):
        wing=obj('Wing',parent=gull)
        animate(wing,lambda o,t:setattr(o.rotation_euler,'x',s*(.18+.45*sin(6*t+i))),step=1)
        loft('Feathers',[((0,0,0),.092,.026),((.017,s*.184,.071),.081,.027),
                          ((-.107,s*.379,.024),.004,.006)],'White',wing,5,(1,0,0))
kit.scene.frame_set(0)
kit.export_clip(ROOT/'tool/lab/assets/harbor.glb','Tide')

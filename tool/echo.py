"""Echo Well | Blender 5.2 -b --factory-startup --python-exit-code 1 -P tool/echo.py"""
from math import cos, sin, tau, sqrt, exp
from random import Random
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as k
from pelican import mesh, bar, obj, animate, ring

k.setup('Signal', dict(Ink='202527', Lead='474C4D', Steel='858989',
                       Chalk='F6F2E7', Stone='C0BAAE', Dust='E0D9CC',
                       Ice='E5EBEB', White='FFFFFA', Flare='FF4712', Burn='BD3015'))
k.scene.render.fps = 10
rng = Random(714)


def box(name, at, size, color, parent=None):
    points = [(a*size[0]/2,b*size[1]/2,c*size[2]/2)
              for c in (-1,1) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    return mesh(name, points, k.strips(4,2)+[(3,2,1,0),(4,5,6,7)],color,parent,at)


def bands(name, pts, n, colors, parent=None):
    count = len(pts)//n
    faces = k.strips(n,count)
    faces += [tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))]
    part = mesh(name,pts,faces,colors[0],parent)
    for c in colors[1:]:
        part.data.materials.append(k.palette[c])
    for f in part.data.polygons:
        f.material_index = min(f.index//n,len(colors)-1)
    return part


# Hexagonal fault columns. A lower shelf in front holds the service buildings.
for i in range(-6,7):
    for j in range(-6,7):
        x,y = (i+.5*(j%2))*.53,j*.459
        d = sqrt(x*x+y*y)
        if d > 2.69 + rng.uniform(-.18,.18):
            continue
        rim = max(0,(d-1.95)*1.6)
        ridge = exp(-((x+1.9)**2 + (y-.6)**2)*1.7)
        z = .02 + rng.uniform(-.04,.04) - (.37 if y<-.55 or x>1.2 else 0)
        z += ridge*1.13 + rim*rng.uniform(-.35,.42)
        bottom = -1.65 + rim*rng.uniform(.03,.4)
        rows = [(bottom,.25),(-1.08,.304),(-1,.307),(z-.105,.306),(z,.27)]
        pts = [(x+r*cos(a),y+r*sin(a),h) for h,r in rows
               for a in (tau*(m+.5)/6 for m in range(6))]
        bands('Strata',pts,6,[rng.choice(['Ink','Lead']), 'Steel',
                              rng.choice(['Stone','Dust']), 'Dust',
                              rng.choice(['Chalk','Dust','Chalk'])])


def polar(i,n,r,z):
    return r*cos(tau*i/n), r*sin(tau*i/n), z


# Rotating azimuth table with a split elevation bearing.
base = obj('Tower pier',at=(-.4,.25,0))
profile = [(-.12,.92),(.2,.92),(.26,.82),(.38,.82),(.4,.72),
           (.51,.72),(.56,.61),(.63,.61)]
bands('Tower table',[polar(i,24,r,z) for z,r in profile for i in range(24)],
      24,['Stone','Steel','Ink','Flare','Ink','Steel','Lead','Ink'],base)
head = obj('Tower sweep',parent=base,at=(0,0,.6))
animate(head,lambda o,t:setattr(o.rotation_euler,'z',.89+.36*sin(t)))
for s in (-1,1):
    x = s*.43
    for y in (-.32,.32):
        bar('Tower brace',(x,y,0),(x,0,1.15),.11,'Chalk',head,5)
    box('Tower frame',(x,0,.47),(.16,.23,.95),'Lead',head)
    bar('Tower pivot',(0,0,1.12),(s*.62,0,1.12),.24,'Ink',head,16)
    bar('Tower bearing',(s*.62,0,1.12),(s*.68,0,1.12),.16,'Flare',head,12)
dish = obj('Dish nod',parent=head,at=(0,0,1.12))
animate(dish,lambda o,t:setattr(o.rotation_euler,'x',.94+.09*sin(t*2)))
bar('Dish motor',(0,0,0),(0,0,.42),.31,'Steel',dish,12)
# Narrow seams separate reflector sectors. Subdivide for the depth sorter.
N = 32
for i in range(N):
    radii = [.12,.42,.79,1.14,1.47,1.74]
    for back in (False,True):
        pts = [polar(i+edge,N,r,.4+.172*r*r-(.055 if back else 0))
               for r in radii for edge in (.009,.991)]
        faces = [(j,j+2,j+3,j+1) for j in range(0,10,2)]
        if back:
            faces = [f[::-1] for f in faces]
        panel = mesh('Dish panel',pts,faces,'Steel' if back else
                     ('Ice' if i%4==0 else 'White'),dish)
        if i in (4,5,6,20,21,22):
            panel.data.materials.append(k.palette['Flare'])
            panel.data.polygons[-1].material_index=1
    if i%2==0:
        p = polar(i,N,1.72,.84)
        q = polar(i,N,.97,.24)
        bar('Dish rib',q,p,.025,'Lead',dish,4)
        bar('Dish tie',q,polar(i+2,N,1.72,.84),.016,'Lead',dish,4)
        bar('Dish rib',q,(0,0,.04),.033,'Ink',dish,4)
        bar('Dish strut',q,polar(i,N,.97,.52),.024,'Lead',dish,4)
for r,z,w,col in [(1.74,.89,.044,'Lead'),(.97,.24,.026,'Ink'),(.135,.41,.03,'Lead')]:
    ring('Dish rim',(0,0,z),r,w,col,dish,N,5,(0,0,1))
for i in range(3):
    for side in (-.09,.09):
        bar('Receiver arm',polar(i+side,3,1.57,.81),polar(i,3,.13,2.01),.023,'Ink',dish,5)
bar('Receiver horn',(0,0,1.65),(0,0,2.06),.115,'Ink',dish,10)
bar('Receiver cap',(0,0,1.92),(0,0,2.19),.177,'Flare',dish,12)
bar('Receiver lens',(0,0,2.19),(0,0,2.25),.098,'Chalk',dish,10)

# Service modules and vent louvers.
for x,y,h in [(1.63,-.36,.67),(.57,-1.41,.51),(-.61,-1.41,.49)]:
    house = obj('Lab module',at=(x,y,-.43))
    box('Lab plinth',(0,0,.1),(1.16,.81,.2),'Ink',house)
    box('Lab wall',(0,0,h/2+.2),(1.08,.72,h),'Chalk',house)
    box('Lab glazing',(0,-.37,h),(.95,.04,.17),'Ink',house)
    box('Lab roof',(0,0,h+.22),(1.14,.79,.08),'Flare' if x>1 else 'Steel',house)
    for j in range(5):
        box('Lab vent',(j*.09-.32,0,h+.29),(.049,.39,.07),'Lead',house)
        box('Lab mullion',(j*.18-.36,-.403,h),(.022,.03,.18),'Stone',house)
    box('Lab hatch',(.549,0,.36),(.04,.29,.39),'Flare',house)
for x,y,z in [(-1.77,-1.23,1.4),(1.86,.76,2.18),(1.41,-1.54,.86)]:
    bar('Tower aerial',(x,y,-.5),(x,y,z),.043,'Ink',None,6)
    bar('Tower beacon',(x,y,z-.29),(x,y,z),.061,'Flare',None,6)
    box('Tower crossbar',(x,y,z-.32),(.13,.46,.066),'Steel')
    for s in (-1,1):
        bar('Tower guy',(x,y,z-.45),(x+.34*s,y,-.36),.011,'Lead',None,4)
for a,b in [((-1.77,-1.23,1.08),(1.41,-1.54,.54)),((1.41,-1.54,.54),(1.86,.76,1.86))]:
    for s in (-.14,.14):
        def cable(t):
            return (a[0]+t*(b[0]-a[0]),a[1]+s+t*(b[1]-a[1]),a[2]+t*(b[2]-a[2])-.94*t*(1-t))
        for i in range(10):
            bar('Cable',cable(i/10),cable((i+1)/10),.013,'Ink',None,4)
k.scene.frame_set(0)
k.export_clip(k.ROOT/'example/assets/echo.glb','Signal')

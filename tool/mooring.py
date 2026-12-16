"""Floating cargo dock. blender -b --factory-startup --python-exit-code 1 -P tool/mooring.py"""
from math import sin, cos, pi, tau
from random import Random
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import ROOT, animate, mesh, obj, bar, loft, ring, ball

kit.setup('Signal', dict(Silver='E2E6EC', Alloy='C4CBD4', Graphite='6E7988',
                         Coal='242830', Ash='555863', Salt='FAFBFE',
                         Clay='D7DCE3', Dust='A3ADB9', Iron='818C99',
                         Cobalt='215CDB', BeaconRed='F33241'))
kit.scene.render.fps = 10
rng = Random(421)


def box(name, at, size, mat, parent=None):
    x, y, z = [a/2 for a in size]
    v = [(i*x,j*y,k*z) for k in (-1,1) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    return mesh(name,v,kit.strips(4,2)+[(3,2,1,0),(4,5,6,7)],mat,parent,at)


# Airship. Material bands follow the pressure envelope's gores.
ship = obj('Courier')
def hover(o,t):
    o.location=(.11+.14*sin(t),-.19+.09*cos(t),3.36+.11*sin(t*2))
    o.rotation_euler=(.036*cos(t),-.046*sin(2*t),.06+.04*sin(t))
animate(ship,hover,('location','rotation_euler'))
profile = [(-2.25,.09),(-2.19,.32),(-2.04,.53),(-1.84,.67),(-1.64,.75),
           (-1.55,.78),(-1.41,.81),(-1.13,.86),(-.8,.88),(-.4,.88),
           (0,.85),(.37,.8),(.58,.755),(.82,.69),(.93,.655),(1.17,.57),
           (1.48,.439),(1.75,.31),(2.05,.188),(2.29,.081)]
hull=loft('Envelope',[((x,0,0),r,r) for x,r in profile],'Silver',ship,28)
for m in ('Alloy','Graphite','Salt','Coal','Cobalt'):
    hull.data.materials.append(kit.palette[m])
for f in hull.data.polygons:
    k,j=divmod(f.index,28)
    f.material_index=(4 if k in [0,4,18,19] else 5 if k==5 else
                      3 if k in [12,14] else
                      2 if j in range(16,26) else 1 if j%2 else 0)
for i in (3,6,10,15):
    x,r=profile[i]
    ring('Rib',(x,0,0),r,.015,'Coal',ship,28,4,(1,0,0))
for i in range(4):
    tail=obj('Stabilizer',parent=ship)
    tail.rotation_euler.x=i*pi/2
    loft('Rudder',[((1.14,0,.37),.05,.04),((1.72,0,.77),.044,.45),
                   ((2.03,0,.68),.033,.49),((2.23,0,.22),.02,.12)],'Salt',tail,6)
    bar('Trim',(1.71,0,1.158),(2.03,0,1.095),.046,'Cobalt',tail,6)
    bar('Brace',(1.29,0,.53),(1.74,0,1.156),.026,'Coal',tail,5)
for s in (-1,1):
    for x in (-1.22,.15):
        bar('Rigging',(x,s*.6,-.39),(x*.7,s*.22,-1.15),.018,'Coal',ship,5)
    bar('Boom',(.29,s*.2,-1.11),(.5,s*1.02,-.77),.075,'Ash',ship)
    bar('Motor',(.22,s*1.02,-.77),(.66,s*1.02,-.77),.144,'Salt',ship,12)
    rotor=obj('Rotor',parent=ship,at=(.735,s*1.02,-.77))
    animate(rotor,lambda o,t:setattr(o.rotation_euler,'x',s*9*t),step=1)
    ring('Shroud',(0,0,0),.51,.04,'Coal',rotor,22,5,(1,0,0))
    for j in range(3):
        a=tau*j/3
        blade=box('Blade',(0,-.23*sin(a),.23*cos(a)),(.04,.092,.46),'Coal',rotor)
        blade.rotation_euler.x=a
    ball('Hub',(0,0,0),(.147,.096,.096),'Alloy',rotor,10)
for z,w,h,m in [(-.96,.54,.17,'Salt'),(-1.11,.51,.15,'Coal'),(-1.26,.49,.14,'Salt'),
                (-1.365,.35,.08,'Ash')]:
    box('Gondola',(-.405,0,z),(1.51,w,h),m,ship)
for i in range(6):
    box('Mullion',(-1.07+.26*i,0,-1.11),(.036,.534,.18),'Ash',ship)

# Cross section of a salt mesa, fractured along hexagonal cooling joints.
for i in range(-4,5):
    for j in range(-3,4):
        x,y=i*.586,(j+.5*(i%2))*.676
        d=(x/2.58)**2+(y/1.86)**2
        if d>1.07: continue
        h=(rng.uniform(-.02,.02) if d<.52 else rng.uniform(-.57,.13))
        if x>1.5 and y>-.3: h+=.44
        pts=[(-1.36,.32),(-1.18,.388),(-.95,.387),(-.9,.384),(h-.084,.386),(h,.33)]
        rock=loft('Salt column',[((x,y,z),r,r) for z,r in pts],'Ash',None,6,(1,0,0))
        for m in ('Dust','Iron',rng.choice(['Salt','Clay','Clay']),'Salt'):
            rock.data.materials.append(kit.palette[m])
        for f in rock.data.polygons:
            f.material_index=min(f.index//6,4)

# Mooring gantry and its braced catwalk.
mast=obj('Dock',at=(-1.67,.05,0))
for i in (-1,1):
    for j in (-1,1):
        bar('Leg',(.33*i,.33*j,-.47),(.191*i,.191*j,1.94),.055,'Coal',mast,5)
        for k in range(3):
            a=.302-k*.038
            bar('Truss',(a*i,a*j,k*.61),((a-.038)*j,-(a-.038)*i,(k+1)*.61),.023,'Iron',mast,4)
for z in (.14,.73,1.34,1.96):
    box('Landing',(0,0,z),(.76,.76,.084),'Coal',mast)
box('Operations',(0,0,1.57),(.61,.605,.36),'Salt',mast)
box('Observation',(0,0,1.798),(.647,.641,.15),'Coal',mast)
box('Beacon',(0,0,2.057),(.65,.64,.118),'BeaconRed',mast)
bar('Aerial',(-.28,0,2.07),(-.28,0,2.59),.022,'Coal',mast)
for i in range(19):
    box('Gangway',(-1.79+i*.193,-.54,.173),(.181,.484,.122),'Clay' if i%4 else 'Alloy')
for y in (-.8,-.28):
    for z in (.09,.37):
        bar('Rail',(-1.91,y,z),(1.81,y,z),.024,'Coal',None,5)
    for i in range(10):
        bar('Post',(-1.8+i*.39,y,-.14),(-1.8+i*.39,y,.4),.022,'Ash',None,4)
for x,y,w,h in [(-.61,.51,.89,.59),(.37,.61,.93,.83),(1.23,.43,.69,.57)]:
    box('Warehouse',(x,y,h*.5-.13),(w,.96,h+.26),'Clay')
    box('Lintel',(x,y,h-.15),(w+.02,.993,.17),'Coal')
    box('Roof',(x,y,h),(w+.064,1.022,.09),'Salt')
    for k in range(4):
        box('Vent',(x-.22+k*.14,y,h+.076),(.07,.62,.075),'Ash')
for x,y,z in [(-.84,-1.1,.11),(-.21,-1.1,.11),(.39,-1.1,.11),(-.73,-1.1,.44)]:
    box('Cargo',(x,y,z),(.56,.33,.319),'Silver' if x<0 else 'Ash')
    for i in range(4):
        box('Ribbing',(x-.205+.134*i,y,z),(.025,.352,.331),'Coal')
for x in (1.64,2.11):
    bar('Tank',(x,.15,-.19),(x,.15,.91),.221,'Salt',None,14)
    bar('Band',(x,.15,.68),(x,.15,.81),.229,'Silver',None,14)
    ball('Cap',(x,.15,.91),(.218,.218,.104),'Dust',None,12)
    bar('Valve',(x,.15,.99),(x,.15,1.18),.041,'Coal')
bar('Pipe',(1.64,.15,1.18),(2.11,.15,1.18),.043,'Coal')
for x in (1.64,2.11):
    ring("Wheel",(x,-.139,.46),.117,.015,"Alloy",None,10,4)
    bar("Spindle",(x,-.154,.46),(x,.12,.46),.028,"Coal",None,6)
    for a in (0,pi/2):
        bar("Spoke",(x-.115*cos(a),-.139,.46-.115*sin(a)),(x+.115*cos(a),-.139,.46+.115*sin(a)),.012,"Alloy",None,4)
kit.scene.frame_set(0)
kit.export_clip(ROOT/'example/assets/mooring.glb','Signal')

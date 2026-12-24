"""Floating cargo dock. blender -b --factory-startup --python-exit-code 1 -P tool/mooring.py"""
from math import sin, cos, pi, tau, sqrt, atan2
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
                         Glacier='A6BCD1', Glass='223954', Cobalt='215CDB', BeaconRed='F33241'))
kit.scene.render.fps = 10
rng = Random(421)


def box(name, at, size, mat, parent=None):
    x, y, z = [a/2 for a in size]
    v = [(i*x,j*y,k*z) for k in (-1,1) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    return mesh(name,v,kit.strips(4,2)+[(3,2,1,0),(4,5,6,7)],mat,parent,at)


# Airship. Material bands follow the pressure envelope's gores.
ship = obj('Courier')
ship.scale = (.845,)*3
def hover(o,t):
    o.location=(-.59+.13*sin(t),.14+.09*cos(t),3.97+.11*sin(t*2))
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

# Split the mesa into two snow-covered headlands. Leave the river cut open
# right through the island, including between the two bridges.
for sign in (-1, 1):
    for i in range(3):
        for j in range(-3, 3):
            x = sign*(1.98+i*.574)
            y = .655*(j+.5*(i%2))
            if i == 2 and abs(y) > 1.4: continue
            h = rng.uniform(-.22,.02)
            if y > -.9 and i < 2: h = .74
            if y > .85 or i == 2: h += rng.uniform(-.3,.42)
            foot = rng.uniform(-1.68,-1.35)
            layers = [(foot,.27),(foot+.24,.38),(-.79,.385),
                      (h-.15,.38),(h-.054,.391),(h,.335)]
            rock = loft('Fjord',[((x,y,z),r,r) for z,r in layers],
                        'Coal',None,6,(1,0,0))
            for m in ('Graphite',rng.choice(['Iron','Dust','Glacier']),'Clay','Salt'):
                rock.data.materials.append(kit.palette[m])
            for f in rock.data.polygons:
                f.material_index = min(f.index//6,4)

# Lower promenade. A tied arch carries the snow deck and the two landings.
walk_y, deck = -1.62, .22
for i in range(26):
    box('Promenade',(-2.5+i*.2,walk_y,deck-.07),(.198,.79,.14),
        'Salt' if i%5 else 'Silver')
for s in (-1,1):
    y = walk_y+s*.433
    for i in range(14):
        x = (i-6.5)*.362
        box('Promenade',(x,y,deck-.082),(.362,.095,.14),'Glass')
        box('Promenade',(x,y,deck+.211),(.362,.032,.035),'Graphite')
    for i in range(15):
        x = (i-7)*.362
        box('Promenade',(x,y,deck+.084),(.035,.037,.27),'Iron')
    def arch(x):
        return (x,y,-.125-.32*x*x)
    for i in range(12):
        x = (i-6)*.3
        bar('Viaduct',arch(x),arch(x+.3),.107,'Clay',None,6)
        if i%2 == 0:
            bar('Viaduct',arch(x),(x,y,deck-.13),.047,'Iron',None,4)
    for x in (-2.31,2.31):
        box('Abutment',(x,y,-.32),(.46,.18,.88),'Alloy')
        box('Abutment',(x,y,-.04),(.49,.21,.1),'Graphite')

# Two portal houses frame the upper gallery. Repeated bays keep depth
# sorting local as the camera moves around the snow roof.
gallery_y, upper = .04, 1.03
for i in range(8):
    x = (i-3.5)*.465
    box('Gallery',(x,gallery_y,upper-.12),(.466,.91,.24),'Silver')
    for s in (-1,1):
        y = gallery_y+s*.47
        box('Gallery',(x,y,upper-.14),(.466,.045,.105),'Glass')
        box('Gallery',(x,y,upper+.18),(.466,.026,.035),'Iron')
        box('Canopy',(x,gallery_y+s*.274,upper+1.014),(.466,.61,.08),
            'Salt').rotation_euler.x = -s*.31
        box('Canopy',(x,gallery_y+s*.558,upper+.89),(.466,.055,.09),'Graphite')
        if i%2 == 0:
            box('Gallery',(x-.23,y,upper+.46),(.065,.063,.92),'Graphite')
            for d in (-1,1):
                bar('Gallery',(x-.23,y,upper+.62),(x-.23+.28*d,y,upper+.89),
                    .039,'Graphite',None,4)
for s in (-1,1):
    x = 2.29*s
    box('Warehouse',(x,.01,1.22),(1.08,1.6,1.01),'Clay')
    box('Observation',(x,.01,1.57),(1.12,1.64,.31),'Glass')
    for k in range(4):
        box('Observation',(x-.46+k*.31,-.819,1.57),(.042,.049,.32),'Silver')
    box('Warehouse',(x,.01,1.781),(1.24,1.76,.12),'Salt')
    box('Warehouse',(x,-.81,1.324),(1.1,.05,.074),'BeaconRed' if s<0 else 'Cobalt')
    box('Warehouse',(x,-.821,.991),(.41,.049,.53),'Coal')
    for dx in (-.404,.404):
        box('Lintel',(x+dx,-.811,1.011),(.108,.051,.18),'Glass')
    for i in range(5):
        box('Stair',(x,-1.29+i*.104,deck+.055+i*.101),(.57,.11,.11),'Alloy')
    for x0 in (x-.318,x+.318):
        bar('Stair',(x0,-1.34,.49),(x0,-.83,1.01),.021,'Coal',None,5)
        for y,z in [(-1.34,.3),(-.83,.726)]:
            box('Stair',(x0,y,z+.137),(.03,.03,.275),'Coal')
    for y in (walk_y-.36,walk_y+.36):
        bar('Lantern',(x,y,deck),(x,y,1.08),.032,'Coal',None,6)
        box('Lantern',(x,y,1.144),(.15,.15,.19),'Salt')
        box('Lantern',(x,y,1.26),(.18,.18,.058),'BeaconRed')
    for y in (-.3,.54):
        bar('Buttress',(s*1.85,y,-.57),(s*.83,y,upper-.17),.092,'Iron',None,5)

# Snow-laden firs give the island a scale reference and soften the cliff edges.
for x,y,h in [(-3.1,-.89,.86),(-3.11,-.32,1.41),(-3.07,.4,1.06),
              (3.14,.62,1.54),(3.1,-.7,1.03),(2.99,-1.08,.67)]:
    bar('Fir',(x,y,-.45),(x,y,h*.42),.068,'Coal',None,5)
    for i in range(3):
        base = h*(.15+.236*i)
        r = (.264-.048*i)*h
        loft('Fir',[((x,y,base+u*h),r*w,r*w)
                    for u,w in [(0,1),(.063,.91),(.425,.02)]],
             'Glacier',None,7,(1,0,0))
        loft('Fir',[((x,y,base+u*h),r*w,r*w)
                    for u,w in [(.057,1.01),(.45,.01)]],
             'Salt',None,7,(1,0,0))

# A moving red cable car under the high gallery.
for y in (.19,.43):
    for i in range(8):
        x = (i-4)*.48
        bar('Cableway',(x,y,.681),(x+.48,y,.681),.028,'Coal',None,5)
cabin = obj('Cable car')
animate(cabin,lambda o,t:setattr(o,'location',(1.29*sin(t+.6),.31,.306)),
        ('location',),step=1)
box('Tram',(0,0,.317),(.32,.32,.102),'Coal',cabin)
box('Tram',(0,0,.226),(.68,.52,.075),'Salt',cabin)
box('Tram',(0,0,.071),(.606,.444,.24),'Glass',cabin)
box('Tram',(0,0,-.149),(.63,.465,.219),'BeaconRed',cabin)
for x in (-.28,0,.28):
    box('Tram',(x,0,.075),(.047,.457,.243),'BeaconRed',cabin)

# Port control and the wind generator.
mast = obj('Dock',at=(-2.52,.41,1.81))
mast.scale.z = .86
for i in (-1,1):
    for j in (-1,1):
        bar('Leg',(.31*i,.31*j,0),(.213*i,.213*j,.71),.045,'Coal',mast,5)
        bar('Truss',(.31*i,.31*j,0),(.213*j,-.213*i,.71),.024,'Iron',mast,4)
for z,w,h,m in [(.68,.71,.13,'Graphite'),(.81,.64,.185,'Salt'),
                (.986,.675,.176,'Glass'),(1.114,.78,.09,'BeaconRed')]:
    box('Observation',(0,0,z),(w,w,h),m,mast)
bar('Aerial',(-.28,0,1.14),(-.28,0,1.54),.019,'Coal',mast)
ball('Beacon',(-.28,0,1.54),(.056,.056,.056),'BeaconRed',mast,6)
loft('Turbine',[((2.42,.59,z),r,r) for z,r in [(1.81,.15),(3.42,.076)]],
     'Silver',None,10,(1,0,0))
bar('Turbine',(2.42,.19,3.42),(2.42,.84,3.42),.161,'Graphite',None,10)
fan = obj('Wind rotor',at=(2.42,.155,3.42))
animate(fan,lambda o,t:setattr(o.rotation_euler,'y',-2*t),step=1)
for i in range(3):
    arm = obj('Vane shaft',parent=fan)
    arm.rotation_euler.y = i*tau/3
    loft('Vane',[((x,0,z),w,.043) for x,z,w in
                 [(0,.08,.045),(.044,.32,.116),(-.026,.89,.051)]],
         'Salt',arm,5,(1,0,0))
    loft('Vane',[((-.026,0,.89),.051,.043),((-.046,0,1.05),.029,.029)],
         'BeaconRed',arm,5,(1,0,0))
ball('Turbine',(0,-.054,0),(.154,.131,.154),'Silver',fan,10)


def patrol(t, a, r):
    """Constant-speed closed track with round turns. Local +X faces forward."""
    distance = (t % tau) / tau * (4*a+tau*r)
    reverse = distance >= 2*a+pi*r
    if reverse:
        distance -= 2*a+pi*r
    if distance <= 2*a:
        x, y, heading = -a+distance, -r, 0
    else:
        heading = (distance-2*a)/r
        x, y = a+r*sin(heading), -r*cos(heading)
    return (-x,-y,pi+heading) if reverse else (x,y,heading)


def walker(name, y, z, phase, coat, size=1):
    # A common clock keeps the feet planted on each straight. Opposite lanes
    # give the workers space to pass. Solve the knee from hip and ankle.
    root = obj(name)
    root.scale = (size,)*3
    a, r, cycles = 1.27, .205, 9
    stride = (4*a+tau*r)/cycles/size
    def route(o,t):
        x,dy,heading = patrol(t+phase,a,r)
        o.location = x,y+dy,z
        o.rotation_euler.z = heading
    animate(root,route,('location','rotation_euler'),step=1)
    torso = obj(name+' body',parent=root)
    def height(t):
        return .296-.015*cos(2*cycles*(t+phase))
    def bob(o,t):
        o.location.z = height(t)
        o.rotation_euler.y = .09
        o.rotation_euler.z = .14*sin(cycles*(t+phase))
    animate(torso,bob,('location','rotation_euler'),step=1)
    loft(name+' parka',[((0,0,h),w,d) for h,w,d in
         [(-.027,.114,.094),(.145,.133,.106),(.222,.085,.08)]],
         coat,torso,7)
    box(name+' pack',(-.112,0,.097),(.074,.172,.186),'Graphite',torso)
    box(name+' stripe',(-.152,0,.112),(.008,.17,.032),'Salt',torso)
    ball(name+' hood',(0,0,.316),(.141,.14,.142),coat,torso,9)
    ball(name+' visor',(.086,0,.322),(.085,.134,.084),'Coal',torso,8)
    box(name+' scarf',(.028,0,.222),(.211,.254,.061),'Salt',torso)

    for side in (-1,1):
        arm = obj(name+' shoulder',parent=torso,at=(0,side*.132,.156))
        animate(arm,lambda o,t:setattr(o.rotation_euler,'y',
            -.12+side*.72*cos(cycles*(t+phase))),step=1)
        bar(name+' sleeve',(0,0,0),(.02,0,-.178),.052,coat,arm,6)
        ball(name+' glove',(.033,0,-.201),(.051,.05,.053),'Coal',arm,6)
        thigh = obj(name+' hip',parent=root)
        shin = obj(name+' knee',parent=root)
        foot = obj(name+' ankle',parent=root)
        bar(name+' trousers',(0,0,0),(0,0,-.167),.057,'Glass',thigh,6)
        bar(name+' gaiter',(0,0,0),(0,0,-.167),.05,'Coal',shin,6)
        box(name+' boot',(.027,0,-.012),(.148,.098,.075),'Coal',foot)
        for frame in range(61):
            t = frame/60*tau
            cycle = (cycles*(t+phase)/tau+(side<0)*.5)%1
            u = max(0,2*cycle-1)
            x = stride*(.25-cycle if cycle < .5 else -.25+.5*u*u*(3-2*u))
            lift = .05+.082*sin(pi*u)**2
            dy, dz = side*.062, height(t)-lift
            offset = sqrt(max(0,.167**2/(x*x+dz*dz)-.25))
            kx, kz = x/2+offset*dz, dz/2-offset*x
            thigh.location = 0,dy,height(t)
            thigh.rotation_euler.y = -atan2(kx,kz)
            shin.location = kx,dy,height(t)-kz
            shin.rotation_euler.y = -atan2(x-kx,dz-kz)
            foot.location = x,dy,lift
            for joint in (thigh,shin,foot):
                joint.keyframe_insert(data_path='location',frame=frame)
                if joint != foot:
                    joint.keyframe_insert(data_path='rotation_euler',frame=frame)


walker('Pilot',walk_y,deck,.53,'BeaconRed')
walker('Rigger',walk_y,deck,3.89,'Cobalt')
walker('Lookout',gallery_y,upper,2.16,'BeaconRed',.89)
kit.scene.frame_set(0)
kit.export_clip(ROOT/'example/assets/mooring.glb','Signal')

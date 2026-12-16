"""Blender 5.2: blender -b --factory-startup --python-exit-code 1 -P tool/pelican.py"""
import bpy
from mathutils import Vector as V, Matrix
from math import sin, cos, pi, atan2, sqrt, acos, radians
from pathlib import Path
import json, struct

ROOT = Path(__file__).resolve().parents[1]
TAU = 2*pi
swatches = dict(Ivory='FFF4D9', Snow='FFFFFA', Pearl='D7E4EB', Ice='B0CDD9',
                Navy='183452', Ink='0E1C33', Blue='40627B', Teal='08B9AC',
                Aqua='6DF7D9', Red='E83939', Wine='B41C42', Leather='783C31',
                Gold='FFBE38', Honey='EF7623', Peach='FFA849', Blush='F48165',
                Cream='FFE4AB', Steel='95B2C4', Silver='E2F3FF', Tyre='202739')
def obj(name, data=None, parent=None, at=(0,0,0)):
    o=bpy.data.objects.new(name,data)
    scene.collection.objects.link(o)
    o.parent=parent
    o.location=at
    return o

def mesh(name, verts, faces, mat, parent=None, at=(0,0,0)):
    m=bpy.data.meshes.new(name)
    m.from_pydata(verts,[],faces)
    m.update()
    m.materials.append(palette[mat])
    m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
    return obj(name,m,parent,at)

def strips(n,rings,loop=False):
    return [(j*n+i,j*n+(i+1)%n,((j+1)%rings)*n+(i+1)%n,((j+1)%rings)*n+i)
            for j in range(rings-(not loop)) for i in range(n)]

# A shaped section is (center, horizontal radius, vertical radius).
def loft(name,sections,mat,parent=None,n=10,axis=(0,1,0),smooth=True):
    n=n*3 if high else n
    raw=[V((*p,w,h)) for p,w,h in sections]
    path=[]
    for i in range(len(raw)-1):
        a,b,c,d=raw[max(i-1,0)],raw[i],raw[i+1],raw[min(i+2,len(raw)-1)]
        steps=4 if high and smooth else 1
        for j in range(steps):
            t=j/steps
            path.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t))
    path.append(raw[-1])
    vertices=[]
    for i,k in enumerate(path):
        tangent=V(path[min(i+1,len(path)-1)][:3])-V(path[max(i-1,0)][:3])
        v=tangent.cross(V(axis)).normalized()
        u=v.cross(tangent).normalized()
        for j in range(n):
            a=TAU*j/n
            vertices.append(V(k[:3])+u*(cos(a)*max(k[3],.0001))+v*(sin(a)*max(k[4],.0001)))
    faces=strips(n,len(path))
    faces+=[tuple(reversed(range(n))),tuple(range(len(vertices)-n,len(vertices)))]
    return mesh(name,vertices,faces,mat,parent)

def ball(name,p,r,mat,parent=None,n=10,tilt=0):
    N=n*(3 if high else 1)
    M=max(4,N//2)
    v=[(0,0,-r[2])]
    for i in range(1,M):
        t=pi*i/M
        v.extend((r[0]*cos(TAU*j/N)*sin(t),r[1]*sin(TAU*j/N)*sin(t),-r[2]*cos(t)) for j in range(N))
    v.append((0,0,r[2]))
    f=[tuple(i+1 for i in face) for face in strips(N,M-1)]
    for j in range(N):
        k=(j+1)%N
        f.extend([(0,1+k,1+j),(len(v)-1,1+(M-2)*N+j,1+(M-2)*N+k)])
    o=mesh(name,v,f,mat,parent,p)
    o.rotation_euler.y=tilt
    return o

def bar(name,a,b,r,mat,parent=None,n=8):
    t=V(b)-V(a)
    axis=(0,1,0) if abs(t.normalized().y)<.95 else (1,0,0)
    return loft(name,[(a,r,r),(b,r,r)],mat,parent,n,axis,False)

def ring(name,p,r,w,mat,parent=None,n=40,m=6,normal=(0,1,0)):
    n*=3 if high else 1
    m*=3 if high else 1
    rot=V((0,0,1)).rotation_difference(V(normal))
    v=[]
    for i in range(n):
        a=TAU*i/n
        for j in range(m):
            b=-TAU*j/m
            v.append(rot@V(((r+w*cos(b))*cos(a),(r+w*cos(b))*sin(a),w*sin(b))))
    return mesh(name,v,strips(m,n,True),mat,parent,p)

def animate(o,fn,fields=('rotation_euler',),step=2):
    for frame in range(0,61,step):
        fn(o,frame/60*TAU)
        for key in fields:o.keyframe_insert(data_path=key,frame=frame)
    fn(o,0)

def wind(o,phase,amount,frequency=3):
    def pose(o,t):
        o.rotation_euler.y=amount*(.74*sin(frequency*t+phase)+.26*sin(2*frequency*t+phase*.5))
        o.rotation_euler.z=amount*.32*cos(2*t+phase)
    animate(o,pose)

def plumage(name,root,tip,w,mat,parent,phase=0,amp=0,thick=.5):
    # Curved tapered vanes with a raised central ridge and pointed tips.
    pivot=obj(name+'.root',None,parent,root) if amp else None
    a,b=V(root),V(tip)
    h=V((0,0,w*.34))
    path=[]
    for t,k in [(0,.14),(.24,.86),(.55,1),(.8,.68),(1,.012)]:
        p=a.lerp(b,t)+h*sin(pi*t)
        path.append((p-(a if pivot else V((0,0,0))),w*k*thick,w*k))
    loft(name,path,mat,pivot or parent,8)
    if amp:wind(pivot,phase,amp)

def bicycle():
    for number,x in enumerate([-1.37,1.37]):
        wheel=obj('Rear wheel' if not number else 'Front wheel',at=(x,0,-1.14))
        animate(wheel,lambda o,t:setattr(o.rotation_euler,'y',3*t))
        ring('Tyre',(0,0,0),.851,.079,'Tyre',wheel,52,8)
        ring('Cream wall',(0,0,0),.773,.039,'Cream',wheel,48)
        ring('Alloy rim',(0,0,0),.725,.019,'Steel',wheel,44)
        bar('Hub',(0,-.14,0),(0,.14,0),.096,'Navy',wheel,12)
        for i in range(16):
            a=TAU*i/16
            bar('Spoke',(0,(-1)**i*.063,0),(.725*cos(a),0,.725*sin(a)),.0085,'Steel',wheel,4)
        for i in range(2):
            a=.4+i*pi
            ball('Amber reflector',(.637*cos(a),0,.637*sin(a)),(.035,.024,.085),'Gold',wheel,8,-a)
        for y in [-.15,.15]:
            ball('Axle nut',(x,y,-1.14),(.062,.037,.062),'Gold',n=8)
    crank=(-.14,0,-1.13)
    for y in [-.106,.106]:
        bar('Chain stay',(-1.37,y,-1.14),(-.14,y,-1.13),.035,'Teal')
        bar('Seat stay',(-1.37,y,-1.14),(-.52,y,-.19),.033,'Teal')
        bar('Fork',(1.37,y,-1.14),(.985,y,.055),.048,'Teal')
    bar('Seat tube',crank,(-.55,0,-.075),.061,'Teal')
    bar('Top tube',(-.49,0,-.24),(.99,0,-.11),.058,'Teal')
    bar('Down tube',crank,(1.07,0,-.31),.068,'Teal')
    bar('Head tube',(1.095,0,-.36),(.95,0,.11),.08,'Aqua')
    bar('Stem',(.97,0,.04),(.855,0,.404),.04,'Silver')
    bar('Stem reach',(.855,0,.404),(1.067,0,.46),.044,'Silver')
    bar('Handlebar',(1.067,-.43,.46),(1.067,.43,.46),.037,'Silver')
    for y in [-.43,.43]:
        bar('Grip',(.83,y,.53),(1.09,y,.46),.058,'Leather')
        ball('Grip cap',(.83,y,.53),(.046,.062,.06),'Gold',n=8)
    ball('Bell',(1.06,-.24,.57),(.093,.085,.088),'Gold')
    ball('Saddle',(-.54,0,-.025),(.4,.27,.102),'Leather',n=16)
    bar('Seatpost',(-.48,0,-.26),(-.55,0,0),.042,'Steel')
    for s in [-1,1]:
        bar('Chain',(-1.37,-.182,-1.14+s*.092),(-.14,-.182,-1.13+s*.236),.014,'Navy')
    ring('Chainring',(-.14,-.183,-1.13),.233,.028,'Navy',n=28)
    ring('Sprocket',(-1.37,-.182,-1.14),.09,.018,'Silver',n=16)
    ball('Crank hub',crank,(.101,.23,.101),'Honey')
    for s in (-1,1):
        y=s*.33
        rotor=obj('Crank',at=(-.14,s*.226,-1.13))
        bar('Crank arm',(0,0,0),(s*.31,0,0),.036,'Silver',rotor)
        bar('Pedal pin',(s*.31,0,0),(s*.31,s*.18,0),.03,'Navy',rotor)
        animate(rotor,lambda o,t:setattr(o.rotation_euler,'y',2*t+.32))
        foot=obj('Webbed foot')
        ball('Pedal',(0,0,0),(.19,.15,.044),'Ink',foot,12)
        ball('Foot pad',(.02,0,.085),(.226,.132,.08),'Honey',foot,12)
        for i in (-1,0,1):
            ball('Webbed toe',(.18-.03*abs(i),i*.081,.064),(.144,.062,.055),'Peach',foot,8)
        thigh=obj('Thigh')
        calf=obj('Shin')
        for bone,r,mat in [(thigh,.114,'Ivory'),(calf,.058,'Honey')]:
            bar('Leg',(0,0,0),(1,0,0),r,mat,bone,10)
        ball('Knee',(0,0,0),(.108,.094,.09),'Peach',calf)
        def pedal(o,t):
            a=2*t+.32
            p=V((-.14+s*.31*cos(a),y,-1.13-s*.31*sin(a)))
            hip=V((-.43,y,.18+.035*sin(4*t)))
            ankle=p+V((-.09,0,.115))
            d=ankle-hip
            knee=hip+d*.5+V((-d.z,0,d.x)).normalized()*sqrt(max(0,.83**2-d.length_squared*.25))
            if o==foot:o.location=p
            else:
                u,v=(hip,knee) if o==thigh else (knee,ankle)
                o.location=u
                o.rotation_euler.y=atan2(u.z-v.z,v.x-u.x)
                o.scale.x=(v-u).length
        for o in (foot,thigh,calf):animate(o,pedal,('location','rotation_euler','scale'),1)

def singer():
    bird=obj('Singer')
    def bounce(o,t):
        o.location.z=.035*sin(4*t)
        o.rotation_euler.x=.032*cos(2*t)
    animate(bird,bounce,('location','rotation_euler'))
    ball('Breast',(-.52,0,.72),(1.045,.615,.766),'Ivory',bird,24,.13)
    loft('Neck', [((x,0,z),w,h) for x,z,w,h in [
        (-.13,.59,.49,.46),(.12,.96,.427,.434),(.17,1.28,.33,.32),
        (.06,1.59,.318,.32),(.09,1.85,.355,.369),(.255,2.13,.35,.365)]],
        'Ivory',bird,18)
    ball('Crown',(.278,0,2.172),(.588,.474,.515),'Ivory',bird,26)
    for i in range(5):
        plumage('Crest',(.17,(i-2)*.068,2.516-i*.047),
                (-.62-.07*sin(i*1.9),(i-2)*.109,2.792-i*.165),.101,'Snow' if i%2==0 else 'Pearl',bird,i*.7,.116)
    for s in (-1,1):
        ball('Eye ring',(.503,.392*s,2.252),(.19,.084,.19),'Honey',bird,16)
        ball('Eye',(.517,.438*s,2.261),(.158,.071,.16),'Snow',bird,16)
        ball('Iris',(.559,.49*s,2.259),(.102,.056,.115),'Navy',bird,14)
        ball('Pupil',(.577,.524*s,2.264),(.071,.035,.087),'Ink',bird,12)
        ball('Catchlight',(.595,.555*s,2.31),(.032,.014,.034),'Snow',bird,10)
        ball('Cheek',(.282,.465*s,2.062),(.115,.027,.059),'Blush',bird,12)
        loft('Brow',[((.352,s*.408,2.437),.008,.008),((.459,s*.397,2.487),.031,.028),
              ((.59,s*.336,2.49),.01,.009)],'Blue',bird,8)
    # Mandibles and expandable throat pouch have separate silhouettes.
    loft('Throat pouch',[((x,0,z),w,h) for x,z,w,h in [
        (.37,1.959,.19,.036),(.54,1.858,.315,.14),(.793,1.717,.36,.236),
        (1.10,1.662,.35,.251),(1.39,1.692,.29,.183),(1.77,1.736,.19,.10),
        (2.05,1.757,.108,.043),(2.16,1.766,.035,.016)]], 'Honey',bird,16)
    loft('Smile',[((x,0,z),w,h) for x,z,w,h in [
        (.392,2.038,.25,.013),(.595,1.992,.362,.035),(.94,1.938,.369,.034),
        (1.42,1.86,.31,.032),(1.936,1.802,.174,.025),(2.18,1.795,.045,.012)]],'Wine',bird,14)
    loft('Bill',[((x,0,z),w,h) for x,z,w,h in [
        (.41,2.064,.274,.032),(.65,2.098,.357,.099),(.809,2.09,.365,.134),
        (1.05,2.045,.353,.122),(1.56,1.949,.28,.10),(2.04,1.877,.146,.076),
        (2.175,1.824,.073,.06),(2.19,1.738,.017,.016)]],'Gold',bird,18)
    for s in [-1,1]:
        ball('Nostril',(.906,s*.321,2.128),(.07,.024,.023),'Leather',bird,8,.16)
    # Tail fan, with separate roots so the wind travels across the feathers.
    for i in range(9):
        k=(i-4)/4
        plumage('Tail',(-1.03,k*.17,.76),(-2.12-.17*cos(k*2),.41*k,1.07+.27*k),
                .14,('Navy','Blue','Ice')[i%3],bird,i*.59,.135, .64)
    for s in (-1,1):
        for j in range(3):
            for i in range(5):
                x=-.41-.152*i
                z=.53+.212*j+.058*i
                y=s*(.604-.063*i-.032*j)
                plumage('Mantle',(x,y,z),(x-.762+.035*j,s*(.635-.068*i-.032*j),z-.13+.167*j),
                         .136,('Blue','Ice','Pearl')[j] if i>2 else ('Ice','Pearl','Snow')[j],
                         bird,i*.71+j,.052+.012*i,.61)
    # Two ribbon ends trail behind a vermilion neckerchief.
    ring('Scarf fold',(.117,0,1.369),.341,.112,'Red',bird,24,8,(.18,0,1))
    ring('Scarf edge',(.105,0,1.464),.338,.059,'Wine',bird,24,6,(.18,0,1))
    ball('Scarf knot',(-.234,-.204,1.442),(.199,.177,.13),'Red',bird,12)
    for i in range(2):
        knot=obj('Ribbon',None,bird,(-.237,-.225,1.443))
        wind(knot,i+.1,.071,2)
        loft('Silk', [((x,-.14*i-.04,z),.068,w) for x,z,w in [
            (0,0,.054),(-.39,.167,.112),(-.816,.122-.086*i,.105),(-1.29,.268-.149*i,.114),
            (-1.73+.17*i,.208-.234*i,.033)]],'Red' if not i else 'Wine',knot,8)
    # Far wing steers. The near wing wraps around the microphone body.
    loft('Steering wing',[((x,y,z),w,h) for x,y,z,w,h in [
        (-.56,.314,1.03,.24,.23),(-.17,.53,.74,.216,.26),(.23,.59,.525,.174,.19),
        (.69,.53,.55,.135,.14),(.976,.433,.59,.127,.098)]],'Pearl',bird,14)
    for i in range(3):
        ball('Handle grip feathers',(.94+i*.075,.42,.563),(.061,.144,.08),'Snow',bird,8)
    loft('Singing wing',[((x,y,z),w,h) for x,y,z,w,h in [
        (-.84,-.365,.97,.159,.191),(-.469,-.548,.927,.214,.328),
        (-.065,-.638,.687,.209,.319),(.315,-.692,.616,.157,.204),
        (.72,-.726,.81,.145,.151),(.915,-.74,.911,.15,.129)]],'Ivory',bird,16)
    for i in range(4):
        plumage('Wing feathers',(-.13,-.826,.568+i*.118),(-.979-.067*i,-.776,.554+i*.147),
                 .091,'Snow' if i%2 else 'Pearl',bird,i,.035,.53)
    handle=obj('Broadcast mic',None,bird,(.935,-.775,.837))
    handle.rotation_euler.y=.819
    bar('Mic barrel',(0,0,-.441),(0,0,.32),.091,'Ink',handle,14)
    for z,r,col in [(-.413,.099,'Gold'),(.245,.099,'Gold'),(.30,.11,'Steel')]:
        ring('Mic band',(0,0,z),r,.02,col,handle,16,5,(0,0,1))
    ball('Mic grille',(0,0,.491),(.194,.194,.244),'Navy',handle,20)
    for i in range(-3,4):
        ring('Grille wire',(0,0,.491+i*.047),.194*sqrt(1-(i*.047/.244)**2),
             .009,'Steel' if i else 'Aqua',handle,16,4,(0,0,1))
    for i in range(8):
        a=i*TAU/8
        loft('Mesh rib',[((.194*cos(a)*sin(b),.194*sin(a)*sin(b),.491+.244*cos(b)),.006,.006)
             for b in [j*pi/8 for j in range(1,8)]],'Blue',handle,4,(-sin(a),cos(a),0),False)
    for i in range(3):
        ball('Grasp',(0,-.083,.104-i*.103),(.158,.085,.062),'Snow' if i!=1 else 'Pearl',handle,10)
    ball('Thumb',(-.103,-.012,.116),(.07,.105,.127),'Pearl',handle,10)

def save(high):
    path=ROOT/'tool/lab/assets'/('pelican_high.glb' if high else 'pelican.glb')
    export_clip(path,'Ride')

def export_clip(path,clip):
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_animation_mode='SCENE',export_anim_scene_split_object=False,
        export_texcoords=False,export_normals=False,export_cameras=False,export_lights=False)
    # Use a stable public clip name independently of the Blender scene exporter.
    b=path.read_bytes()
    n=struct.unpack_from('<I',b,12)[0]
    d=json.loads(b[20:20+n])
    assert len(d['animations'])==1
    d['animations'][0]['name']=clip
    j=json.dumps(d,separators=(',',':')).encode()
    j+=b' '*(-len(j)%4)
    path.write_bytes(b[:8]+struct.pack('<II',len(b)-n+len(j),len(j))+b[16:20]+j+b[20+n:])
    print('MODEL',path,len(d['nodes']),sum(d['accessors'][p['indices']]['count']//3 for m in d['meshes'] for p in m['primitives']),len(d['animations'][0]['channels']),path.stat().st_size)

def studio():
    # Add the studio only after exporting, so the app asset stays transparent.
    target=V((0,0,.4))
    camera=obj('Portrait',bpy.data.cameras.new('Portrait'),at=(3,-13,1.7))
    camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO'
    camera.data.ortho_scale=5.55
    scene.camera=camera
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.render.resolution_x=scene.render.resolution_y=900
    scene.render.film_transparent=True
    scene.world=bpy.data.worlds.new('Fill')
    scene.world.color=(.44,.5,.65)
    for name,p,power,size,col in [
        ('Key',(-3,-5,7),680,5,(1,.87,.7)),('Bounce',(5,-4,3),410,4,(.74,.9,1)),
        ('Rim',(-2,3,4),800,3,(.73,.91,1))]:
        lamp=obj(name,bpy.data.lights.new(name,'AREA'),at=p)
        lamp.data.energy=power
        lamp.data.size=size
        lamp.data.color=col
        lamp.rotation_euler=(target-lamp.location).to_track_quat('-Z','Y').to_euler()
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.shading.color_type='MATERIAL'
            space.overlay.show_overlays=False
            space.region_3d.view_location=target
            space.region_3d.view_distance=7
            space.region_3d.view_perspective='CAMERA'
    # Key 60 closes the loop. Skip that duplicate pose in Blender playback.
    scene.frame_end=59
    bpy.context.preferences.filepaths.save_version=0
    (ROOT/'models').mkdir(exist_ok=True)

def setup(clip,colors,dense=False):
    global palette, scene, high
    high=dense
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name=clip
    scene.frame_start,scene.frame_end=0,60
    scene.render.fps=30
    palette={}
    for name,code in colors.items():
        mat=bpy.data.materials.new(name)
        mat.diffuse_color=[(int(code[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1]
        mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=mat.diffuse_color
        palette[name]=mat

if __name__=='__main__':
    for high in (False,True):
        setup('Ride',swatches,high)
        bicycle()
        singer()
        scene.frame_set(0)
        save(high)
        if high:
            studio()
            bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'models/Pelican.blend'),compress=True)

"""Run with Blender 5.2 in background mode, --factory-startup -P tool/squirrel.py."""
import sys
from pathlib import Path
from math import sin, cos, pi, sqrt
import bpy
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pelican as kit
from pelican import obj, loft, ball, animate, ring, bar, ROOT

colors = dict(Shell='158C87', Jade='40D5AD', Mint='A0FFE0', Ocean='19536A',
              Velvet='132F47', Ink='321C29', Amber='EC8238', Copper='B34927',
              Custard='FFE2A6', Milk='FFF3D7', Coral='FF8A78', Rose='D64D51',
              Shine='FFFFFF', Brass='FFBB3C', Honey='F59423', Wood='77362B',
              Nut='D86B24', Leaf='A2CD45')
kit.setup('Acorn', colors)
scene = kit.scene

# A plump toy torso with paired elytra, belly plates and a turned hem.
body = obj('Pip', at=(.43, 0, -.98))
def breathe(o,t):
    o.location.z = -.98 + .044*sin(2*t)
    o.rotation_euler.y = .038*sin(t)
animate(body,breathe,('location','rotation_euler'))
ball('Romper',(0,0,.19),(.845,.68,.90),'Velvet',body,22)
for i in range(3):
    ball('Quilt',(0,-.495,.29-i*.258),(.672-.063*i,.237,.277),'Jade' if i==0 else 'Shell',body,16)
for s in (-1,1):
    ball('Wing case',(s*.536,.318,.247),(.485,.593,.925),'Shell',body,20,-s*.23)
    ball('Piping',(s*.834,.143,.21),(.183,.34,.744),'Jade',body,14,-s*.28)
    ball('Pants',(s*.411,0,-.49),(.355,.405,.394),'Ocean',body,14)
    ball('Boot',(s*.44,-.141,-.743),(.401,.53,.31),'Shell',body,18)
    ball('Sole',(s*.44,-.14,-.899),(.403,.54,.17),'Velvet',body,16)
    ball('Sock',(s*.426,0,-.515),(.403,.492,.123),'Brass',body,14)
    for j in range(3):
        ball('Toe',(s*.44+.134*(j-1),-.64+.035*abs(j-1),-.777),(.054,.058,.064),'Mint',body,8)

# A thick curling brush. Each stripe follows the bend of the tail.
tail = obj('Brush pivot',None,body,(-.45,.47,-.26))
def swish(o,t):
    o.rotation_euler.y = .069*sin(t+.65)
    o.rotation_euler.x = .089*cos(t)
animate(tail,swish)
curve = [(0,0,.22),(-.54,.055,.34),(-1.12,.295,.468),(-1.55,.72,.53),
         (-1.79,1.28,.57),(-1.8,1.82,.56),(-1.62,2.25,.478),(-1.27,2.51,.384),
         (-.912,2.54,.288),(-.64,2.38,.183),(-.57,2.15,.078),(-.67,2.01,.004)]
# Subdivide the centerline, then wrap a striped tube around it.
from mathutils import Vector
path = []
for i in range(len(curve)-1):
    a,b,c,e = [Vector(curve[j]) for j in (max(i-1,0),i,i+1,min(i+2,len(curve)-1))]
    for t in (0,.333,.667):
        path.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-e)*t*t+(-a+3*b-3*c+e)*t**3))
path.append(Vector(curve[-1]))
rows = []
for i,(x,z,r) in enumerate(path):
    dx,dz,_ = path[min(i+1,len(path)-1)]-path[max(0,i-1)]
    norm = sqrt(dx*dx+dz*dz)
    rows.append([(x-r*dz*sin(a)/norm,r*cos(a),z+r*dx*sin(a)/norm)
                 for a in [j*pi/12 for j in range(24)]])
shape = kit.mesh('Brush',sum(rows,[]),kit.strips(24,len(rows)),'Amber',tail)
for color in ('Copper','Custard'):
    shape.data.materials.append(kit.palette[color])
for face in shape.data.polygons:
    j = face.index%24
    face.material_index = 2 if j in (11,12,0,23) else 1 if j in (4,5,6,7,16,17,18,19) else 0
# The head tilts independently. Coordinates below are relative to the chin.
head = obj('Curious tilt',None,body,(0,-.02,1.0))
def nod(o,t):
    o.rotation_euler.y = .082*sin(t-.6)
    o.rotation_euler.z = .095*sin(t)
    o.rotation_euler.x = .037*cos(2*t)
animate(head,nod)
ball('Hood',(0,0,.892),(1.352,1.047,1.177),'Shell',head,30)
def bands(name, rows, materials, parent):
    n = len(rows[0])
    shape = kit.mesh(name, sum(rows,[]), kit.strips(n,len(rows)),materials[0],parent)
    data = shape.data
    names = list(dict.fromkeys(materials))
    for color in names[1:]:
        data.materials.append(kit.palette[color])
    for face in data.polygons:
        face.material_index = names.index(materials[face.index//n])

# Continuous padded oval around the face opening.
rim = [(-.34,1.24,1.04),(-.55,1.29,1.035),(-.695,1.256,1.01),
       (-.779,1.2,.955),(-.801,1.166,.917),(-.791,1.081,.835),(-.64,1.02,.77)]
angles = [2*pi*i/40 for i in range(40)]
bands('Binding',[[(w*cos(a),y,.84+h*sin(a)) for a in angles] for y,w,h in rim],
      ['Shell','Velvet','Velvet','Brass','Brass','Velvet'],head)
# One surface for both coat colors, so the chin never intersects the eyes.
rows = []
for j in range(21):
    row = []
    for a in angles:
        t = pi*(.001+.998*j/20)
        t += (.092*cos(2*a)+.033*cos(4*a))*sin(t)**4
        row.append((1.133*cos(a)*sin(t),-.754+.637*sin(a)*sin(t),.824-.872*cos(t)))
    rows.append(row)
bands('Face',rows,['Custard']*9+['Amber']*11,head)
for s in (-1,1):
    ball('Tuft ear',(s*1.062,-.079,1.695),(.338,.277,.467),'Copper',head,18,s*.52)
    ball('Ear rim',(s*1.076,-.184,1.699),(.294,.233,.395),'Amber',head,16,s*.52)
    ball('Ear lining',(s*1.095,-.317,1.716),(.193,.115,.275),'Coral',head,14,s*.52)
    ball('Blusher',(s*.76,-1.193,.536),(.164,.049,.09),'Coral',head,14,-s*.1)
    eye = obj('Blink',None,head,(s*.515,-1.344,.889))
    def blink(o,t):
        o.scale.z = 1-.93*max(0,1-abs(t/pi-1.4)*14)
    animate(eye,blink,('scale',),1)
    ball('Eye',(0,0,0),(.18,.108,.228),'Ink',eye,18)
    ball('Glint',(-.053,-.095,.081),(.065,.035,.071),'Shine',eye,10)
    ball('Spark',(.069,-.093,-.072),(.026,.021,.029),'Custard',eye,8)
    ball('Brow',(s*.507,-1.264,1.195),(.114,.038,.039),'Wood',head,10,s*.23)
    ball('Muzzle',(s*.137,-1.382,.536),(.227,.117,.149),'Milk',head,16)
    ball('Tooth',(s*.059,-1.446,.362),(.056,.039,.082),'Shine',head,10)
    for j in range(3):
        ball('Freckle',(s*(.415+.071*j),-1.36+.015*j,.556+.054*(j%2)),(.023,.024,.023),'Wood',head,8)
ball('Smile',(0,-1.389,.418),(.189,.057,.146),'Ink',head,16)
ball('Nose',(0,-1.478,.66),(.139,.074,.086),'Wood',head,16)
ball('Nose shine',(-.036,-1.545,.687),(.035,.014,.017),'Milk',head,8)
# Padded forked rhinoceros beetle horn, plus two plush bug eyes.
ball('Horn base',(0,-.382,1.928),(.351,.377,.191),'Brass',head,16)
loft('Rhino horn',[((0,y,z),r,r) for y,z,r in [
    (-.391,1.92,.271),(-.514,2.113,.219),(-.608,2.314,.14),(-.66,2.47,.164)]],
    'Ocean',head,14,(1,0,0))
for s in (-1,1):
    loft('Prong',[((s*x,y,z),r,r) for x,y,z,r in [
        (.008,-.645,2.374,.146),(.173,-.681,2.488,.138),(.296,-.674,2.644,.105),
        (.324,-.652,2.762,.041),(.307,-.646,2.792,.01)]],'Ocean',head,12)
    ball('Hood eye',(s*.61,-.68,1.734),(.184,.138,.203),'Mint',head,14)
    ball('Button',(s*.61,-.785,1.731),(.127,.082,.142),'Velvet',head,14)
    ball('Dot',(s*.61-.036,-.856,1.778),(.04,.033,.042),'Shine',head,8)
    for j in range(3):
        ball('Rivet',(s*1.237,-.416,.554+.263*j),(.072,.093,.067),'Brass',head,10)

# The arms travel together with the acorn.
hug = obj('Hug',None,body,(0,-.909,.196))
def cuddle(o,t):
    o.location.z = .196+.063*cos(2*t)
    o.rotation_euler.y = -.078*sin(t)
animate(hug,cuddle,('location','rotation_euler'))
for s in (-1,1):
    ball('Sleeve',(s*.706,.405,.144),(.296,.32,.463),'Ocean',hug,16,s*.373)
    ball('Cuff',(s*.557,.163,-.012),(.23,.226,.252),'Jade',hug,14)
    ball('Mitten',(s*.476,.009,-.025),(.218,.204,.232),'Amber',hug,16)
    ball('Thumb',(s*.372,-.211,.038),(.101,.089,.126),'Custard',hug,10)
loft('Acorn',[((0,0,z),r,r) for z,r in [
    (-.489,.014),(-.403,.198),(-.294,.314),(-.094,.374),(.126,.35),(.204,.234)]],
    'Nut',hug,22)
ball('Cap',(0,0,.154),(.432,.432,.216),'Wood',hug,18)
bar('Stem',(0,0,.246),(.082,0,.468),.056,'Wood',hug)
ball('Sprout',(-.12,-.038,.363),(.174,.085,.068),'Leaf',hug,12,.42)
for i in range(12):
    a = i*pi/6
    ball('Scallop',(.35*cos(a),.35*sin(a),.111),(.08,.08,.073),'Wood',hug,8)

scene.frame_set(0)
kit.export_clip(ROOT/'tool/lab/assets/squirrel.glb','Acorn')
kit.studio()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'models/Squirrel.blend'),compress=True)

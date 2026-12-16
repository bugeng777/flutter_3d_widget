"""Build the folding perpetual calendar with Python 3 (no external assets)."""
import json
from math import sin, cos, pi
from pathlib import Path
import struct

# Original condensed numerals, in a 75 x 124 design grid. The inside
# counters are holes, filled with the same paper as the surrounding margin.
zero = [(14,0),(61,0),(75,14),(75,110),(61,124),(14,124),(0,110),(0,14)]
top = [(28,19),(47,19),(51,23),(51,48),(47,52),(28,52),(24,48),(24,23)]
bottom = [(x,124-y) for x,y in top]
glyphs = [
    [zero, [(29,20),(46,20),(51,25),(51,99),(46,104),(29,104),(24,99),(24,25)]],
    [[(0,21),(34,0),(58,0),(58,103),(75,103),(75,124),(2,124),(2,103),(32,103),(32,27),(0,46)]],
    [[(0,14),(14,0),(61,0),(75,14),(75,56),(25,96),(25,102),(75,102),(75,124),(0,124),(0,86),(50,46),(50,26),(46,22),(29,22),(25,26),(25,38),(0,38)]],
    [[(0,14),(14,0),(61,0),(75,14),(75,50),(63,61),(75,72),(75,110),(61,124),(14,124),(0,110),(0,87),(25,87),(25,98),(29,102),(46,102),(50,98),(50,78),(45,73),(22,73),(22,51),(45,51),(50,46),(50,26),(46,22),(29,22),(25,26),(25,37),(0,37)]],
    [[(30,0),(67,0),(67,76),(75,76),(75,97),(67,97),(67,124),(43,124),(43,97),(0,97),(0,74)],[(21,76),(43,76),(43,19)]],
    [[(1,0),(74,0),(74,22),(25,22),(25,46),(61,46),(75,60),(75,110),(61,124),(14,124),(0,110),(0,86),(25,86),(25,98),(29,102),(46,102),(50,98),(50,71),(46,67),(1,67)]],
    [[(14,0),(61,0),(75,14),(75,36),(51,36),(51,25),(46,20),(29,20),(24,25),(24,51),(61,51),(75,65),(75,110),(61,124),(14,124),(0,110),(0,14)],bottom],
    [[(0,0),(75,0),(75,24),(39,124),(12,124),(49,23),(0,23)]],
    [zero,top,bottom],
]
glyphs.append([[(75-x,124-y) for x,y in contour] for contour in glyphs[6]])

data=bytearray()
doc=dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[0])],
         nodes=[],meshes=[],materials=[],bufferViews=[],accessors=[])
materials={}
def material(name):
    if name not in materials:
        materials[name]=len(materials)
        doc['materials'].append(dict(name=name))
    return materials[name]

def accessor(rows,kind):
    values=[v for row in rows for v in row]
    blob=struct.pack('<%df'%len(values),*values)
    i=len(doc['bufferViews'])
    doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(blob)))
    data.extend(blob)
    doc['accessors'].append(dict(bufferView=i,componentType=5126,count=len(rows),
        type=kind,min=list(map(min,zip(*rows))),max=list(map(max,zip(*rows)))))
    return i

# Each band's triangles tile a sheet exactly, including the print. This
# avoids interpenetration of overlaid ink and paper during the turn.
step=10
bands=16
unit=.011
for j in range(bands):
    y0=j*step
    groups={}
    def quad(name,l0,r0,l1,r1,topY,botY):
        def pt(x,y):
            return ((x-200)*unit,(y0-y)*unit,0.)
        a,b,c,d=pt(l0,topY),pt(r0,topY),pt(r1,botY),pt(l1,botY)
        groups.setdefault(name,[]).extend([a,d,c,a,c,b])
        if name in ('Base','Slash'):
            groups.setdefault('Reverse',[]).extend([a,b,c,a,c,d])

    def tile(x,width,paths,ink,paper):
        edges=[]
        ys={y0,y0+step}
        for path in paths:
            for (a,b),(c,d) in zip(path,path[1:]+path[:1]):
                if b==d or max(b,d)<=y0 or min(b,d)>=y0+step:
                    continue
                edges.append((a,b,c,d))
                ys.update([k for k in (b,d) if y0<k<y0+step])
        ys=sorted(ys)
        for lo,hi in zip(ys,ys[1:]):
            cuts=[]
            for a,b,c,d in edges:
                if min(b,d)<(lo+hi)/2<max(b,d):
                    cuts.append(tuple(x+a+(t-b)*(c-a)/(d-b) for t in (lo,hi)))
            cuts.sort(key=sum)
            assert len(cuts)%2==0
            left=(x,x)
            for i,right in enumerate(cuts+[(x+width,x+width)]):
                if left!=right:
                    quad(ink if i%2 else paper,left[0],right[0],left[1],right[1],lo,hi)
                left=right

    for i,x in enumerate([15,99,226,310]):
        for digit in range([2,10,4,10][i]):
            tile(x,75,[[(a,b+21) for a,b in path] for path in glyphs[digit]],
                 f'Ink{i}{digit}',f'Sheet{i}{digit}')
        a,b,c,d=[((k-200)*unit,-v*unit,0.) for k,v in [(x,0),(x+75,0),(x+75,step),(x,step)]]
        groups.setdefault('Reverse',[]).extend([a,b,c,a,c,d])
    for x,width in [(0,15),(90,9),(301,9),(385,15)]:
        tile(x,width,[],'Slash','Base')
    tile(174,52,[[(38,21),(47,21),(14,145),(5,145)]],'Slash','Base')
    primitives=[]
    for name,verts in groups.items():
        primitives.append(dict(attributes=dict(POSITION=accessor(verts,'VEC3')),material=material(name)))
    doc['meshes'].append(dict(primitives=primitives))
    node=dict(name=f'Leaf.{j}',mesh=j,translation=[0,1.28 if j==0 else -step*unit,0])
    if j<bands-1:
        node['children']=[j+1]
    doc['nodes'].append(node)

# A wave of bending moves up to the binding. Each child rotates relative
# to its parent, keeping the seams closed and the paper length constant.
times=[i/32 for i in range(33)]
clock=accessor([(t,) for t in times],'SCALAR')
def angle(t,j):
    if j<0:return 0
    u=min(1,max(0,(t-.36*(1-j/(bands-1)))/.64))
    return -pi*u*u*(3-2*u)
clip=dict(name='Turn',channels=[],samplers=[])
for j in range(bands):
    angles=[(angle(t,j)-angle(t,j-1))/2 for t in times]
    out=accessor([(sin(a),0,0,cos(a)) for a in angles],'VEC4')
    clip['samplers'].append(dict(input=clock,output=out))
    clip['channels'].append(dict(sampler=j,target=dict(node=j,path='rotation')))
doc['animations']=[clip]
doc['buffers']=[dict(byteLength=len(data))]
meta=json.dumps(doc,separators=(',',':')).encode()
meta+=b' '*(-len(meta)%4)
glb=struct.pack('<4sIII4s',b'glTF',2,28+len(data)+len(meta),len(meta),b'JSON')+meta
glb+=struct.pack('<I4s',len(data),b'BIN\0')+data
(Path(__file__).resolve().parents[1]/'example/assets/calendar.glb').write_bytes(glb)

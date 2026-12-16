"""Run with Blender --background --factory-startup --python tool/robot.py."""
import bpy
from math import pi
from pathlib import Path
from mathutils import Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
palette = {}
for name, rgb in dict(shell='EDF4FF', glass='17233C', glow='34FFE2',
                      trim='5261EA', joint='384973', orange='FF8844').items():
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = [((int(rgb[i:i+2], 16)/255)**2.2) for i in (0,2,4)] + [1]
    mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = mat.diffuse_color
    palette[name] = mat


def part(name, xyz, dims, color, bevel=0):
    if bevel:
        bpy.ops.mesh.primitive_cube_add(size=1, location=xyz)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=.5, location=xyz)
    obj = bpy.context.object
    obj.name = name + (".L" if xyz[0]<0 else ".R" if xyz[0]>0 else "")
    obj.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = obj.modifiers.new('Round', 'BEVEL')
        mod.width, mod.segments = bevel, 4
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(palette[color])


def ring(radius, tube, y, color):
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=tube,
        major_segments=48, minor_segments=12, location=(0,y,0), rotation=(pi/2,0,0))
    bpy.context.object.name = "Chest" if color=="trim" else "Halo"
    bpy.context.object.data.materials.append(palette[color])


ring(.91,.245,0,'trim')
ring(.87,.075,-.23,'glow')
part('Helmet',(0,0,1.65),(2.48,1.3,1.36),'shell',.47)
part('Visor',(0,-.69,1.65),(2.14,.55,1.04),'glass',.27)
part('Aerial',(0,0,2.48),(.09,.09,.45),'joint',.04)
part('Beacon',(0,0,2.75),(.33,.33,.33),'orange')
for s in (-1,1):
    part('Eye',(.43*s,-.99,1.68),(.205,.105,.4),'glow',.05)
    part('Ear',(1.22*s,0,1.6),(.32,.74,.78),'trim',.15)
    part('Shoulder',(1.24*s,.1,.24),(.5,.5,.5),'joint')
    part('Arm',(1.49*s,0,.04),(.55,.71,1.03),'shell',.26)
    part('Grip',(1.49*s,0,-.53),(.48,.55,.46),'orange')
    part('Leg',(.58*s,0,-1.17),(.43,.45,.89),'joint',.19)
    part('Boot',(.58*s,-.13,-1.72),(.93,1.13,.62),'shell',.26)
    part('Sole',(.58*s,-.13,-2.01),(.88,1.04,.16),'trim',.075)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# A rigid arm and its child grip rotate around a shared shoulder pivot.
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 1, 61
arm = bpy.data.objects['Arm.R']
grip = bpy.data.objects['Grip.R']
pivot = (1.36, 0, .32)
arm.data.transform(Matrix.Translation(tuple(-v for v in pivot)))
arm.location = pivot
grip.parent = arm
grip.location = tuple(-v for v in pivot)
for frame, degrees in [(1, 0), (14, 118), (23, 88), (32, 121), (41, 88), (48, 117), (61, 0)]:
    arm.rotation_euler.y = -degrees*pi/180
    arm.keyframe_insert(data_path='rotation_euler', frame=frame)
arm.animation_data.action.name = 'Wave'
scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).resolve().parents[1]/'tool/lab/assets/orbit.glb'),
                          export_format='GLB', export_yup=True, export_texcoords=False, export_normals=False)

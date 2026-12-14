# Blender (bpy) script — builds the same pallet scene natively in Blender and renders it.
# Run:  blender -b -P blender_pallet.py   (Blender not installed in the session container → NOT executed here)
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("brick"); mat.diffuse_color = (0.949, 0.42, 0.114, 1)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.09)); p = bpy.context.object; p.scale = (3.2, 2.2, 0.18)
for l in range(4):
    for i in range(4):
        for j in range(2):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(-1.17 + i*0.78, -0.53 + j*1.06, 0.39 + l*0.4))
            b = bpy.context.object; b.scale = (0.74, 1.02, 0.38); b.data.materials.append(mat)
bpy.ops.object.camera_add(location=(7, -8, 6), rotation=(1.1, 0, 0.72)); bpy.context.scene.camera = bpy.context.object
bpy.ops.object.light_add(type="SUN", location=(5, -4, 9))
bpy.context.scene.render.filepath = "//pallet_blender.png"; bpy.ops.render.render(write_still=True)

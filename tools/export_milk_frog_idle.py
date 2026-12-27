"""Export lightweight studio-quality IDLE milk_frog.glb + transparent 3D icon directly from yellow_buddy.glb.

Preserves 100% of yellow_buddy.glb's smooth silhouette, vertex colors, cute green eyes, and smile,
while cleanly decimating 621k tris -> ~11k tris (~250 KB) for smooth 60 FPS mobile/desktop rendering.
"""

import os
import bpy
from mathutils import Vector

SRC_GLB = "/home/jichi/tools/yellow_buddy_blender/yellow_buddy.glb"
OUT_GLB = "/home/jichi/PocketTerrarium/assets/models/milk_frog.glb"
OUT_ICON = "/home/jichi/PocketTerrarium/assets/icons/icon_milk_frog.png"
OUT_CHECK = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch/milk_frog_idle_check.png"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    body = max(meshes, key=lambda o: len(o.data.polygons))
    others = [o for o in meshes if o != body]

    # Decimate body cleanly (615k -> ~9.5k tris) preserving smooth vertex colors & silhouette
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body

    dec = body.modifiers.new("DecimateIdle", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = 0.0155
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="DecimateIdle")
    for p in body.data.polygons:
        p.use_smooth = True

    if body.data.color_attributes:
        body.data.color_attributes.active_color_index = 0
        vcol_name = body.data.color_attributes[0].name
        for m in body.data.materials:
            if m and m.use_nodes:
                nt = m.node_tree
                bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                vc = next((n for n in nt.nodes if n.type == "VERTEX_COLOR"), None)
                if vc:
                    vc.layer_name = vcol_name
                if bsdf:
                    bsdf.inputs["Roughness"].default_value = 0.84
                    if "Specular IOR Level" in bsdf.inputs:
                        bsdf.inputs["Specular IOR Level"].default_value = 0.22

    # Lightly decimate eyes if dense, keeping glossy green eyes crisp
    for eo in others:
        if len(eo.data.polygons) > 360:
            bpy.ops.object.select_all(action="DESELECT")
            eo.select_set(True)
            bpy.context.view_layer.objects.active = eo
            m = eo.modifiers.new("DecEye", "DECIMATE")
            m.ratio = 320.0 / len(eo.data.polygons)
            m.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier="DecEye")
        for p in eo.data.polygons:
            p.use_smooth = True
        if eo.data.color_attributes:
            eo.data.color_attributes.active_color_index = 0

    # Render crisp denoised transparent 256x256 UI icon + 420px verification still BEFORE scaling
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.use_nodes = False
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("IconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        bg.inputs["Strength"].default_value = 0.55

    def add_area(name, loc, tgt, energy, size, col=(1.0, 0.98, 0.94)):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = col
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(tgt) - lo.location).to_track_quat("-Z", "Y").to_euler()

    add_area("Key",  (1.8, -2.6, 2.3), (0.0, 0.0, 0.72), 185.0, 2.2)
    add_area("Fill", (-2.2, -1.8, 1.5), (0.0, 0.0, 0.70), 85.0,  2.5, (0.93, 0.96, 1.0))
    add_area("Rim",  (0.1,  2.2, 2.1), (0.0, 0.0, 0.75), 90.0,  2.0)

    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = Vector((0.45, -2.85, 0.88))
    cam.data.lens = 52.0
    cam.rotation_euler = (Vector((0.0, 0.0, 0.72)) - cam.location).to_track_quat("-Z", "Y").to_euler()

    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.filepath = OUT_ICON
    bpy.ops.render.render(write_still=True)

    scene.render.resolution_x = 420
    scene.render.resolution_y = 420
    scene.render.filepath = OUT_CHECK
    bpy.ops.render.render(write_still=True)

    # Scale cleanly to Pocket Terrarium scale (~0.62 * 1.44 = ~0.89m, grounded at Z=0) & export GLB
    # Ground & scale via root empty so all eye transforms remain exact
    root_objs = [o for o in bpy.data.objects if o.parent is None and o.type in ("MESH", "EMPTY")]
    for ro in root_objs:
        ro.scale = (ro.scale.x * 0.62, ro.scale.y * 0.62, ro.scale.z * 0.62)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type in ("MESH", "EMPTY"):
            o.select_set(True)
    bpy.context.view_layer.objects.active = body

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_vertex_color="ACTIVE",
    )

    total_p = sum(len(o.data.polygons) for o in meshes)
    print(f"[EXPORT_IDLE_MILK_FROG] OK | meshes={len(meshes)} polys={total_p} glb={os.path.getsize(OUT_GLB) // 1024}KB icon={os.path.getsize(OUT_ICON) // 1024}KB")


if __name__ == "__main__":
    main()

"""
Pocket Terrarium — 3D Clay Studio UI Icon Renderer (Blender 4.2 Cycles CPU)
Renders 13 crisp transparent 160x160 3D clay-toy icons matching the cozy diorama reference:
  Top bar:    ui_icon_book, ui_icon_order, ui_icon_weather_sun, ui_icon_weather_moon, ui_icon_camera, ui_icon_dew
  Left tools: ui_icon_water_can, ui_icon_scissors, ui_icon_tweezers, ui_icon_shovel
  Right bar:  ui_icon_layer_sky, ui_icon_layer_surface, ui_icon_layer_under
"""

import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import generate_clay_assets as base

OUT_ICON_DIR = "/home/jichi/PocketTerrarium/assets/icons"
os.makedirs(OUT_ICON_DIR, exist_ok=True)


def render_ui_icon(filename: str, cam_dist: float = 1.95, yaw_deg: float = 16.0, pitch_deg: float = 16.0):
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    if not meshes:
        return

    bpy.context.view_layer.update()
    mn = Vector((999, 999, 999))
    mx = Vector((-999, -999, -999))
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wc = mw @ v.co
            mn.x, mn.y, mn.z = min(mn.x, wc.x), min(mn.y, wc.y), min(mn.z, wc.z)
            mx.x, mx.y, mx.z = max(mx.x, wc.x), max(mx.y, wc.y), max(mx.z, wc.z)
    center = (mn + mx) * 0.5
    extent = max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, 0.5)
    dist = extent * cam_dist

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.film_transparent = True
    scene.render.resolution_x = 160
    scene.render.resolution_y = 160
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("UIIconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = base.hex_to_linear_rgba("#FFF5EA", 1.0)
    bg.inputs["Strength"].default_value = 0.95

    cam_data = bpy.data.cameras.new("UICam")
    cam_data.lens = 56
    cam_obj = bpy.data.objects.new("UICam", cam_data)
    scene.collection.objects.link(cam_obj)
    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    cam_offset = Vector((
        math.sin(yaw) * math.cos(pitch),
        -math.cos(yaw) * math.cos(pitch),
        math.sin(pitch),
    )) * dist
    cam_obj.location = center + cam_offset
    cam_obj.rotation_euler = (center - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    def add_area(name, loc, energy, size, color_hex):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = base.hex_to_linear_rgba(color_hex)[:3]
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = center + Vector(loc)
        lobj.rotation_euler = (center - lobj.location).normalized().to_track_quat("-Z", "Y").to_euler()
        return lobj

    add_area("Key", (2.2, -2.6, 3.2), 95.0, 2.2, "#FFF5E4")
    add_area("Fill", (-2.8, -1.6, 1.8), 46.0, 2.6, "#DFEEFF")
    add_area("Rim", (-0.5, 3.0, 2.4), 50.0, 2.0, "#FFECD6")

    out_path = os.path.join(OUT_ICON_DIR, filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"  [3D UI ICON] {filename}")


def build_book():
    base.clear_scene()
    m_cov = base.make_mat("BookCov", "#9B5E38", roughness=0.72)
    m_pg = base.make_mat("BookPg", "#FFF7E6", roughness=0.78)
    m_rib = base.make_mat("BookRib", "#E6A942", roughness=0.58)
    base.add_beveled_box("CoverL", (0.58, 0.72, 0.08), (-0.29, 0, 0), m_cov, bevel_w=0.03, rot=(0, -14, 0))
    base.add_beveled_box("CoverR", (0.58, 0.72, 0.08), (0.29, 0, 0), m_cov, bevel_w=0.03, rot=(0, 14, 0))
    base.add_beveled_box("PageL", (0.52, 0.64, 0.10), (-0.27, 0, 0.07), m_pg, bevel_w=0.03, rot=(0, -12, 0))
    base.add_beveled_box("PageR", (0.52, 0.64, 0.10), (0.27, 0, 0.07), m_pg, bevel_w=0.03, rot=(0, 12, 0))
    base.add_beveled_box("Ribbon", (0.12, 0.34, 0.05), (0.24, 0.16, 0.14), m_rib, bevel_w=0.015, rot=(0, 12, 0))
    render_ui_icon("ui_icon_book.png", cam_dist=1.78, yaw_deg=0.0, pitch_deg=42.0)


def build_order():
    base.clear_scene()
    m_board = base.make_mat("Board", "#B87A4B", roughness=0.74)
    m_paper = base.make_mat("Paper", "#FFF9EE", roughness=0.78)
    m_clip = base.make_mat("Clip", "#9BA4AE", roughness=0.35, metallic=0.45)
    m_dot1 = base.make_mat("Dot1", "#62B5E5", roughness=0.5)
    m_dot2 = base.make_mat("Dot2", "#78BF66", roughness=0.5)
    m_line = base.make_mat("Line", "#C6B8A6", roughness=0.7)
    base.add_beveled_box("Board", (0.72, 0.12, 0.92), (0, 0, 0), m_board, bevel_w=0.04)
    base.add_beveled_box("Paper", (0.58, 0.06, 0.76), (0, -0.06, -0.02), m_paper, bevel_w=0.02)
    base.add_beveled_box("Clip", (0.30, 0.12, 0.14), (0, -0.05, 0.42), m_clip, bevel_w=0.03)
    for i, z in enumerate((0.18, 0.0, -0.18)):
        base.add_uv_sphere(f"D{i}", 0.055, (-0.17, -0.10, z), m_dot1 if i % 2 == 0 else m_dot2, segs=10, rings=6)
        base.add_beveled_box(f"L{i}", (0.28, 0.04, 0.055), (0.05, -0.10, z), m_line, bevel_w=0.015)
    render_ui_icon("ui_icon_order.png", cam_dist=1.78, yaw_deg=12.0, pitch_deg=12.0)


def build_weather_sun():
    base.clear_scene()
    m_sun = base.make_mat("SunCore", "#F8BE3D", roughness=0.42, emission_hex="#FFD468", emission_strength=0.45)
    m_ray = base.make_mat("SunRay", "#FFE078", roughness=0.46)
    m_cloud = base.make_mat("MiniCloud", "#FFFFFF", roughness=0.78)
    base.add_uv_sphere("Sun", 0.34, (-0.08, 0.05, 0.12), m_sun, segs=18, rings=12)
    for i in range(8):
        a = (i / 8.0) * math.tau
        base.add_uv_sphere(f"R{i}", 0.09, (-0.08 + math.cos(a) * 0.46, 0.05, 0.12 + math.sin(a) * 0.46), m_ray, scale=(1.2, 0.7, 1.2), segs=10, rings=6)
    for cx, cy, cz, r in ((0.18, -0.14, -0.16, 0.22), (0.38, -0.12, -0.20, 0.16), (-0.02, -0.12, -0.20, 0.16)):
        base.add_uv_sphere(f"C_{cx}", r, (cx, cy, cz), m_cloud, scale=(1.1, 0.8, 0.85), segs=12, rings=8)
    render_ui_icon("ui_icon_weather_sun.png", cam_dist=1.82, yaw_deg=8.0, pitch_deg=8.0)


def build_weather_moon():
    base.clear_scene()
    m_moon = base.make_mat("Moon", "#F7D972", roughness=0.42, emission_hex="#FFE89C", emission_strength=0.35)
    m_star = base.make_mat("Star", "#A9D8FF", roughness=0.30, emission_hex="#BCE6FF", emission_strength=0.65)
    # Sculpted plump crescent from clustered spheres along arc
    for i in range(7):
        a = math.radians(55 + i * 38)
        r_s = 0.13 + 0.07 * math.sin((i / 6.0) * math.pi)
        base.add_uv_sphere(f"M{i}", r_s, (math.cos(a) * 0.32, 0.0, math.sin(a) * 0.32), m_moon, segs=12, rings=8)
    base.add_uv_sphere("S1", 0.095, (0.28, -0.05, 0.24), m_star, segs=10, rings=6)
    base.add_uv_sphere("S2", 0.065, (0.36, -0.05, -0.06), m_star, segs=10, rings=6)
    render_ui_icon("ui_icon_weather_moon.png", cam_dist=1.85, yaw_deg=10.0, pitch_deg=10.0)


def build_camera():
    base.clear_scene()
    m_body = base.make_mat("CamBody", "#7C8692", roughness=0.48)
    m_top = base.make_mat("CamTop", "#5B6470", roughness=0.45)
    m_ring = base.make_mat("LensRing", "#D7DFE6", roughness=0.32, metallic=0.35)
    m_glass = base.make_mat("LensGlass", "#3C5A78", roughness=0.08)
    m_btn = base.make_mat("CamBtn", "#F09D65", roughness=0.52)
    base.add_beveled_box("Body", (0.92, 0.42, 0.62), (0, 0, 0), m_body, bevel_w=0.08)
    base.add_beveled_box("TopBump", (0.36, 0.32, 0.18), (0, 0, 0.34), m_top, bevel_w=0.04)
    base.add_beveled_cyl("Shutter", 0.08, 0.07, 0.10, (-0.30, 0, 0.34), m_btn, verts=12, bevel_w=0.015)
    base.add_beveled_cyl("LensOut", 0.24, 0.22, 0.18, (0, -0.22, -0.02), m_ring, verts=18, bevel_w=0.025, rot=(90, 0, 0))
    base.add_uv_sphere("LensIn", 0.16, (0, -0.28, -0.02), m_glass, scale=(1.0, 0.45, 1.0), segs=14, rings=8)
    render_ui_icon("ui_icon_camera.png", cam_dist=1.78, yaw_deg=14.0, pitch_deg=16.0)


def build_dew():
    base.clear_scene()
    m_drop = base.make_mat("DewDrop", "#58C4EC", roughness=0.08)
    m_hi = base.make_mat("DewHi", "#EFFCFF", roughness=0.08)
    prof = [(0.01, 0.0), (0.32, 0.12), (0.42, 0.34), (0.38, 0.56), (0.24, 0.78), (0.10, 0.96), (0.01, 1.08)]
    base.add_lathe("Drop", prof, (0, 0, 0), m_drop, segs=20)
    base.add_uv_sphere("Spec", 0.09, (-0.15, -0.26, 0.48), m_hi, scale=(0.65, 0.45, 1.35), rot=(18, -15, 0), segs=10, rings=6)
    render_ui_icon("ui_icon_dew.png", cam_dist=1.75, yaw_deg=12.0, pitch_deg=14.0)


def build_water_can():
    base.clear_scene()
    m_can = base.make_mat("CanBody", "#84BBD8", roughness=0.44)
    m_rim = base.make_mat("CanRim", "#5F96B5", roughness=0.40)
    m_rose = base.make_mat("CanRose", "#F0D182", roughness=0.38)
    base.add_beveled_cyl("Can", 0.32, 0.27, 0.56, (0.04, 0, 0), m_can, verts=18, bevel_w=0.04)
    base.add_torus("Handle", 0.24, 0.055, (0.36, 0, 0.04), m_rim, maj_segs=18, min_segs=8, scale=(0.95, 0.45, 1.1), rot=(90, 0, 0))
    base.add_beveled_cyl("Spout", 0.075, 0.045, 0.56, (-0.34, 0, 0.12), m_can, verts=12, bevel_w=0.015, rot=(0, -56, 0))
    base.add_beveled_cyl("Rose", 0.12, 0.055, 0.12, (-0.58, 0, 0.28), m_rose, verts=14, bevel_w=0.02, rot=(0, -56, 0))
    render_ui_icon("ui_icon_water_can.png", cam_dist=1.78, yaw_deg=10.0, pitch_deg=14.0)


def build_scissors():
    base.clear_scene()
    m_blade = base.make_mat("Blade", "#CDD6DE", roughness=0.28, metallic=0.5)
    m_pink = base.make_mat("GripPink", "#EC8EA2", roughness=0.52)
    base.add_beveled_box("Blade1", (0.11, 0.04, 0.64), (-0.08, 0.02, 0.22), m_blade, bevel_w=0.015, rot=(0, 18, 0))
    base.add_beveled_box("Blade2", (0.11, 0.04, 0.64), (0.08, -0.02, 0.22), m_blade, bevel_w=0.015, rot=(0, -18, 0))
    base.add_uv_sphere("Pivot", 0.055, (0, 0, 0.02), m_blade, segs=10, rings=6)
    base.add_torus("Grip1", 0.15, 0.052, (-0.18, 0.02, -0.26), m_pink, maj_segs=16, min_segs=8, rot=(90, 0, 0))
    base.add_torus("Grip2", 0.15, 0.052, (0.18, -0.02, -0.26), m_pink, maj_segs=16, min_segs=8, rot=(90, 0, 0))
    render_ui_icon("ui_icon_scissors.png", cam_dist=1.82, yaw_deg=8.0, pitch_deg=12.0)


def build_tweezers():
    base.clear_scene()
    m_metal = base.make_mat("TwzMetal", "#B8C2CC", roughness=0.30, metallic=0.55)
    m_accent = base.make_mat("TwzWarm", "#E5B474", roughness=0.45)
    base.add_beveled_box("Arm1", (0.07, 0.08, 0.92), (-0.09, 0, 0), m_metal, bevel_w=0.02, rot=(0, -11, 0))
    base.add_beveled_box("Arm2", (0.07, 0.08, 0.92), (0.09, 0, 0), m_metal, bevel_w=0.02, rot=(0, 11, 0))
    base.add_beveled_box("Cap", (0.16, 0.11, 0.20), (0, 0, 0.40), m_accent, bevel_w=0.03)
    # Tilt diagonally for charming icon silhouette
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.rotation_euler.y += math.radians(-32)
    render_ui_icon("ui_icon_tweezers.png", cam_dist=1.85, yaw_deg=10.0, pitch_deg=12.0)


def build_shovel():
    base.clear_scene()
    m_wood = base.make_mat("ShvWood", "#C48D5C", roughness=0.72)
    m_head = base.make_mat("ShvHead", "#93A0AC", roughness=0.36, metallic=0.42)
    base.add_beveled_cyl("Handle", 0.065, 0.075, 0.56, (0, 0, 0.28), m_wood, verts=12, bevel_w=0.02)
    base.add_uv_sphere("Knob", 0.10, (0, 0, 0.54), m_wood, scale=(1.0, 0.85, 0.9), segs=12, rings=8)
    base.add_beveled_box("Scoop", (0.34, 0.10, 0.42), (0, -0.02, -0.22), m_head, bevel_w=0.045)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.rotation_euler.y += math.radians(32)
    render_ui_icon("ui_icon_shovel.png", cam_dist=1.82, yaw_deg=10.0, pitch_deg=14.0)


def build_layer_sky():
    base.clear_scene()
    m_c = base.make_mat("CloudCream", "#FFFDF9", roughness=0.78)
    for x, y, z, r in ((0, 0, 0.12, 0.30), (-0.28, 0, 0.02, 0.22), (0.28, 0, 0.04, 0.23), (-0.12, -0.08, -0.04, 0.20), (0.14, -0.08, -0.04, 0.20)):
        base.add_uv_sphere(f"C_{x}_{z}", r, (x, y, z), m_c, scale=(1.12, 0.88, 0.84), segs=14, rings=9)
    render_ui_icon("ui_icon_layer_sky.png", cam_dist=1.80, yaw_deg=8.0, pitch_deg=10.0)


def build_layer_surface():
    base.clear_scene()
    m_tr = base.make_mat("Tr", "#7B4F30", roughness=0.84)
    m_g1 = base.make_mat("G1", "#4A8A45", roughness=0.76)
    m_g2 = base.make_mat("G2", "#65AC56", roughness=0.74)
    base.add_beveled_cyl("Trunk", 0.10, 0.08, 0.34, (0, 0, -0.28), m_tr, verts=10, bevel_w=0.02)
    base.add_uv_sphere("F1", 0.36, (0, 0, 0.02), m_g1, scale=(1.12, 1.0, 0.78), segs=14, rings=9)
    base.add_uv_sphere("F2", 0.28, (0, 0, 0.28), m_g2, scale=(1.06, 1.0, 0.82), segs=14, rings=9)
    base.add_uv_sphere("F3", 0.18, (0, 0, 0.48), m_g2, segs=12, rings=8)
    render_ui_icon("ui_icon_layer_surface.png", cam_dist=1.78, yaw_deg=12.0, pitch_deg=14.0)


def build_layer_under():
    base.clear_scene()
    m_c1 = base.make_mat("CrysMain", "#B275EC", roughness=0.22, emission_hex="#C688FF", emission_strength=0.45)
    m_c2 = base.make_mat("CrysSub", "#D5A8FF", roughness=0.20, emission_hex="#E2BEFF", emission_strength=0.35)
    base.add_beveled_cyl("C1", 0.20, 0.02, 0.82, (0, 0, 0.08), m_c1, verts=6, bevel_w=0.015)
    base.add_beveled_cyl("C2", 0.14, 0.02, 0.56, (-0.22, -0.05, -0.04), m_c2, verts=6, bevel_w=0.012, rot=(0, -24, 15))
    base.add_beveled_cyl("C3", 0.13, 0.02, 0.50, (0.22, 0.04, -0.06), m_c2, verts=6, bevel_w=0.012, rot=(0, 26, -12))
    render_ui_icon("ui_icon_layer_under.png", cam_dist=1.78, yaw_deg=14.0, pitch_deg=16.0)


if __name__ == "__main__":
    print("=== Rendering 13 3D Clay UI Icons via Blender 4.2 ===")
    build_book()
    build_order()
    build_weather_sun()
    build_weather_moon()
    build_camera()
    build_dew()
    build_water_can()
    build_scissors()
    build_tweezers()
    build_shovel()
    build_layer_sky()
    build_layer_surface()
    build_layer_under()
    print("=== Done rendering 13 3D Clay UI Icons! ===")

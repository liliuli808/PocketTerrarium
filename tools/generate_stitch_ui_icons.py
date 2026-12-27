"""
Pocket Terrarium — Stitch UI Icon Set (Blender 4.2 Cycles CPU)

Renders the redesigned "奶油低饱和毛玻璃风 / Cream Frosted-Glass & Handcrafted Clay"
UI icon set (192x192 transparent PNG) to assets/icons/stitch/:
  Top bar:    ui_icon_book, ui_icon_order, ui_icon_weather_sun, ui_icon_weather_moon, ui_icon_camera, ui_icon_dew
  Left tools: ui_icon_water_can, ui_icon_scissors, ui_icon_tweezers, ui_icon_shovel
  Right bar:  ui_icon_layer_sky, ui_icon_layer_surface, ui_icon_layer_under
  Extras:     ui_icon_shelf, ui_icon_seal, ui_icon_reset, ui_icon_lock

Run:  ~/tools/blender-4.2.23-linux-x64/blender -b -P tools/generate_stitch_ui_icons.py
"""

import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import generate_clay_assets as base

OUT_ICON_DIR = "/home/jichi/PocketTerrarium/assets/icons/stitch"
os.makedirs(OUT_ICON_DIR, exist_ok=True)

# Design tokens for the redesigned icon set (DESIGN.md)
CREAM = "#FFF8EB"
CREAM_DEEP = "#F6EAD6"
INK = "#7D5F47"
WARM_BROWN = "#A98660"
HONEY = "#E0A546"
HONEY_LIGHT = "#F2C14E"
LEAF = "#7FA96B"
LEAF_LIGHT = "#A3C994"
WATER = "#7FB7C9"
WATER_DEEP = "#5E9DB8"
NIGHT = "#6E7FB0"
AMETHYST = "#9A88D8"
AMETHYST_LIGHT = "#C3B6F0"
TERRACOTTA = "#E3A05F"
WOOD = "#D2A874"


def render_ui_icon(filename: str, cam_dist: float = 1.82, yaw_deg: float = 12.0, pitch_deg: float = 14.0):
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
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.film_transparent = True
    scene.render.resolution_x = 192
    scene.render.resolution_y = 192
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("StitchIconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = base.hex_to_linear_rgba("#FFF8EB", 1.0)
    bg.inputs["Strength"].default_value = 1.0

    cam_data = bpy.data.cameras.new("StitchIconCam")
    cam_data.lens = 56
    cam_obj = bpy.data.objects.new("StitchIconCam", cam_data)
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

    add_area("Key", (2.4, -2.8, 3.2), 105.0, 2.6, "#FFF4DF")
    add_area("Fill", (-2.8, -1.8, 1.8), 52.0, 2.8, "#E3F0FF")
    add_area("Rim", (-0.4, 3.0, 2.4), 55.0, 2.2, "#FFEBD2")

    out_path = os.path.join(OUT_ICON_DIR, filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"  [STITCH UI ICON] {filename}")


# ---------------------------------------------------------------- Top bar

def build_book():
    base.clear_scene()
    m_cov = base.make_mat("BookCov", HONEY, roughness=0.70)
    m_pg = base.make_mat("BookPg", CREAM, roughness=0.80)
    m_spine = base.make_mat("BookSpine", WARM_BROWN, roughness=0.74)
    m_rib = base.make_mat("BookRib", LEAF, roughness=0.62)
    m_star = base.make_mat("BookStar", CREAM_DEEP, roughness=0.45, emission_hex="#FFF3D6", emission_strength=0.15)
    base.add_beveled_box("Spine", (0.16, 0.78, 0.10), (0, 0, 0), m_spine, bevel_w=0.04)
    base.add_beveled_box("CoverL", (0.56, 0.72, 0.08), (-0.30, 0, 0), m_cov, bevel_w=0.03, rot=(0, -14, 0))
    base.add_beveled_box("CoverR", (0.56, 0.72, 0.08), (0.30, 0, 0), m_cov, bevel_w=0.03, rot=(0, 14, 0))
    base.add_beveled_box("PageL", (0.50, 0.64, 0.10), (-0.28, 0, 0.07), m_pg, bevel_w=0.03, rot=(0, -12, 0))
    base.add_beveled_box("PageR", (0.50, 0.64, 0.10), (0.28, 0, 0.07), m_pg, bevel_w=0.03, rot=(0, 12, 0))
    base.add_beveled_box("Ribbon", (0.11, 0.36, 0.05), (0.27, 0.18, 0.14), m_rib, bevel_w=0.015, rot=(0, 12, 0))
    base.add_uv_sphere("Star", 0.10, (-0.30, -0.04, 0.14), m_star, scale=(1.0, 1.0, 0.45), segs=12, rings=8)
    render_ui_icon("ui_icon_book.png", cam_dist=1.80, yaw_deg=0.0, pitch_deg=42.0)


def build_order():
    base.clear_scene()
    m_env = base.make_mat("Envelope", CREAM, roughness=0.72)
    m_flap = base.make_mat("EnvelopeFlap", CREAM_DEEP, roughness=0.72)
    m_seal = base.make_mat("WaxSeal", HONEY, roughness=0.46, emission_hex="#F0B65A", emission_strength=0.10)
    m_leaf = base.make_mat("SprigLeaf", LEAF, roughness=0.68)
    m_leaf2 = base.make_mat("SprigLeaf2", LEAF_LIGHT, roughness=0.68)
    base.add_beveled_box("Body", (0.94, 0.18, 0.66), (0, 0, 0), m_env, bevel_w=0.10)
    base.add_beveled_box("FlapA", (0.50, 0.08, 0.12), (-0.20, -0.10, 0.15), m_flap, bevel_w=0.035, rot=(0, 28, 0))
    base.add_beveled_box("FlapB", (0.50, 0.08, 0.12), (0.20, -0.10, 0.15), m_flap, bevel_w=0.035, rot=(0, -28, 0))
    base.add_uv_sphere("Seal", 0.14, (0, -0.13, -0.04), m_seal, scale=(1.0, 0.42, 1.0), segs=14, rings=8)
    base.add_uv_sphere("LeafA", 0.12, (-0.20, 0.10, 0.36), m_leaf, scale=(1.5, 0.45, 0.72), rot=(0, -38, 0), segs=12, rings=8)
    base.add_uv_sphere("LeafB", 0.10, (0.12, 0.10, 0.40), m_leaf2, scale=(1.4, 0.45, 0.70), rot=(0, 34, 0), segs=12, rings=8)
    render_ui_icon("ui_icon_order.png", cam_dist=1.80, yaw_deg=10.0, pitch_deg=10.0)


def build_weather_sun():
    base.clear_scene()
    m_sun = base.make_mat("SunCore", HONEY_LIGHT, roughness=0.44, emission_hex="#FFD97A", emission_strength=0.40)
    m_ray = base.make_mat("SunRay", HONEY, roughness=0.48)
    m_cloud = base.make_mat("MiniCloud", CREAM, roughness=0.80)
    base.add_uv_sphere("Sun", 0.34, (-0.06, 0.06, 0.14), m_sun, segs=18, rings=12)
    for i in range(8):
        a = (i / 8.0) * math.tau
        base.add_uv_sphere(f"R{i}", 0.085, (-0.06 + math.cos(a) * 0.46, 0.06, 0.14 + math.sin(a) * 0.46), m_ray, scale=(1.2, 0.7, 1.2), segs=10, rings=6)
    for cx, cy, cz, r in ((0.16, -0.16, -0.16, 0.22), (0.36, -0.14, -0.20, 0.16), (-0.02, -0.14, -0.20, 0.16)):
        base.add_uv_sphere(f"C_{cx}", r, (cx, cy, cz), m_cloud, scale=(1.1, 0.8, 0.85), segs=12, rings=8)
    render_ui_icon("ui_icon_weather_sun.png", cam_dist=1.82, yaw_deg=8.0, pitch_deg=8.0)


def build_weather_moon():
    base.clear_scene()
    m_moon = base.make_mat("Moon", "#F7DC86", roughness=0.42, emission_hex="#FFE9A8", emission_strength=0.35)
    m_star = base.make_mat("Star", WATER, roughness=0.32, emission_hex="#BDE6F5", emission_strength=0.45)
    m_cloud = base.make_mat("NightCloud", NIGHT, roughness=0.66)
    for i in range(7):
        a = math.radians(55 + i * 38)
        r_s = 0.13 + 0.07 * math.sin((i / 6.0) * math.pi)
        base.add_uv_sphere(f"M{i}", r_s, (math.cos(a) * 0.32, 0.0, math.sin(a) * 0.32), m_moon, segs=12, rings=8)
    base.add_uv_sphere("S1", 0.095, (0.30, -0.04, 0.24), m_star, segs=10, rings=6)
    base.add_uv_sphere("S2", 0.065, (0.38, -0.04, -0.04), m_star, segs=10, rings=6)
    for cx, cy, cz, r in ((-0.10, -0.18, -0.30, 0.16), (0.12, -0.18, -0.32, 0.12)):
        base.add_uv_sphere(f"C_{cx}", r, (cx, cy, cz), m_cloud, scale=(1.2, 0.7, 0.7), segs=12, rings=8)
    render_ui_icon("ui_icon_weather_moon.png", cam_dist=1.85, yaw_deg=10.0, pitch_deg=10.0)


def build_camera():
    base.clear_scene()
    m_body = base.make_mat("CamBody", TERRACOTTA, roughness=0.52)
    m_top = base.make_mat("CamTop", WARM_BROWN, roughness=0.50)
    m_ring = base.make_mat("LensRing", CREAM, roughness=0.36, metallic=0.15)
    m_glass = base.make_mat("LensGlass", WATER_DEEP, roughness=0.08)
    m_btn = base.make_mat("CamBtn", LEAF, roughness=0.55)
    base.add_beveled_box("Body", (0.94, 0.42, 0.62), (0, 0, 0), m_body, bevel_w=0.10)
    base.add_beveled_box("TopBump", (0.34, 0.30, 0.16), (-0.06, 0, 0.33), m_top, bevel_w=0.05)
    base.add_beveled_cyl("Shutter", 0.09, 0.09, 0.08, (0.28, 0, 0.34), m_btn, verts=14, bevel_w=0.02)
    base.add_beveled_cyl("LensOut", 0.25, 0.23, 0.18, (0, -0.22, -0.02), m_ring, verts=20, bevel_w=0.03, rot=(90, 0, 0))
    base.add_uv_sphere("LensIn", 0.16, (0, -0.29, -0.02), m_glass, scale=(1.0, 0.42, 1.0), segs=14, rings=8)
    base.add_uv_sphere("LensHi", 0.05, (-0.06, -0.33, 0.04), m_ring, scale=(1.0, 0.3, 1.0), segs=8, rings=6)
    render_ui_icon("ui_icon_camera.png", cam_dist=1.78, yaw_deg=14.0, pitch_deg=16.0)


def build_dew():
    base.clear_scene()
    m_drop = base.make_mat("DewDrop", HONEY_LIGHT, roughness=0.10, emission_hex="#FFD66E", emission_strength=0.18)
    m_hi = base.make_mat("DewHi", CREAM, roughness=0.08)
    m_base = base.make_mat("DewLeaf", LEAF, roughness=0.66)
    prof = [(0.01, 0.0), (0.32, 0.12), (0.42, 0.34), (0.38, 0.56), (0.24, 0.78), (0.10, 0.96), (0.01, 1.08)]
    base.add_lathe("Drop", prof, (0, 0, 0.02), m_drop, segs=20)
    base.add_uv_sphere("Spec", 0.09, (-0.15, -0.26, 0.50), m_hi, scale=(0.65, 0.45, 1.35), rot=(18, -15, 0), segs=10, rings=6)
    base.add_uv_sphere("LeafA", 0.09, (-0.22, 0.04, 0.02), m_base, scale=(1.5, 0.5, 0.5), rot=(0, -18, 0), segs=10, rings=6)
    base.add_uv_sphere("LeafB", 0.08, (0.22, 0.04, 0.02), m_base, scale=(1.5, 0.5, 0.5), rot=(0, 18, 0), segs=10, rings=6)
    render_ui_icon("ui_icon_dew.png", cam_dist=1.78, yaw_deg=12.0, pitch_deg=14.0)


# ---------------------------------------------------------------- Left tools

def build_water_can():
    base.clear_scene()
    m_can = base.make_mat("CanBody", WATER, roughness=0.48)
    m_rim = base.make_mat("CanRim", WATER_DEEP, roughness=0.44)
    m_rose = base.make_mat("CanRose", HONEY, roughness=0.42)
    m_leaf = base.make_mat("CanLeaf", LEAF, roughness=0.65)
    base.add_beveled_cyl("Can", 0.32, 0.27, 0.56, (0.04, 0, 0), m_can, verts=18, bevel_w=0.05)
    base.add_torus("Handle", 0.24, 0.055, (0.36, 0, 0.04), m_rim, maj_segs=18, min_segs=8, scale=(0.95, 0.45, 1.1), rot=(90, 0, 0))
    base.add_beveled_cyl("Spout", 0.075, 0.045, 0.56, (-0.34, 0, 0.12), m_can, verts=12, bevel_w=0.02, rot=(0, -56, 0))
    base.add_beveled_cyl("Rose", 0.13, 0.06, 0.13, (-0.58, 0, 0.28), m_rose, verts=14, bevel_w=0.025, rot=(0, -56, 0))
    base.add_uv_sphere("LeafA", 0.09, (0.02, 0.0, 0.33), m_leaf, scale=(1.5, 0.5, 0.5), rot=(0, -20, 0), segs=10, rings=6)
    base.add_uv_sphere("LeafB", 0.08, (0.14, 0.0, 0.35), m_leaf, scale=(1.4, 0.5, 0.5), rot=(0, 30, 0), segs=10, rings=6)
    render_ui_icon("ui_icon_water_can.png", cam_dist=1.80, yaw_deg=10.0, pitch_deg=14.0)


def build_scissors():
    base.clear_scene()
    m_blade = base.make_mat("Blade", "#DDD5C7", roughness=0.28, metallic=0.30)
    m_honey = base.make_mat("GripHoney", HONEY, roughness=0.54)
    m_leaf = base.make_mat("GripLeaf", LEAF, roughness=0.54)
    base.add_beveled_box("Blade1", (0.12, 0.045, 0.66), (-0.08, 0.02, 0.22), m_blade, bevel_w=0.02, rot=(0, 18, 0))
    base.add_beveled_box("Blade2", (0.12, 0.045, 0.66), (0.08, -0.02, 0.22), m_blade, bevel_w=0.02, rot=(0, -18, 0))
    base.add_uv_sphere("Pivot", 0.06, (0, 0, 0.02), m_honey, segs=10, rings=6)
    base.add_torus("Grip1", 0.155, 0.062, (-0.18, 0.02, -0.26), m_honey, maj_segs=16, min_segs=8, rot=(90, 0, 0))
    base.add_torus("Grip2", 0.155, 0.062, (0.18, -0.02, -0.26), m_leaf, maj_segs=16, min_segs=8, rot=(90, 0, 0))
    render_ui_icon("ui_icon_scissors.png", cam_dist=1.84, yaw_deg=8.0, pitch_deg=12.0)


def build_tweezers():
    base.clear_scene()
    m_metal = base.make_mat("TwzMetal", WARM_BROWN, roughness=0.42, metallic=0.15)
    m_tip = base.make_mat("TwzTip", CREAM, roughness=0.50)
    m_accent = base.make_mat("TwzWarm", HONEY, roughness=0.48)
    base.add_beveled_box("Arm1", (0.075, 0.085, 0.92), (-0.09, 0, 0), m_metal, bevel_w=0.025, rot=(0, -11, 0))
    base.add_beveled_box("Arm2", (0.075, 0.085, 0.92), (0.09, 0, 0), m_metal, bevel_w=0.025, rot=(0, 11, 0))
    base.add_beveled_box("Tip1", (0.07, 0.08, 0.16), (-0.03, 0, -0.50), m_tip, bevel_w=0.02, rot=(0, -4, 0))
    base.add_beveled_box("Tip2", (0.07, 0.08, 0.16), (0.03, 0, -0.50), m_tip, bevel_w=0.02, rot=(0, 4, 0))
    base.add_beveled_box("Cap", (0.18, 0.12, 0.22), (0, 0, 0.40), m_accent, bevel_w=0.035)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.rotation_euler.y += math.radians(-32)
    render_ui_icon("ui_icon_tweezers.png", cam_dist=1.88, yaw_deg=10.0, pitch_deg=12.0)


def build_shovel():
    base.clear_scene()
    m_wood = base.make_mat("ShvWood", WOOD, roughness=0.74)
    m_head = base.make_mat("ShvHead", LEAF, roughness=0.42)
    m_band = base.make_mat("ShvBand", HONEY, roughness=0.50)
    base.add_beveled_cyl("Handle", 0.065, 0.075, 0.56, (0, 0, 0.28), m_wood, verts=12, bevel_w=0.025)
    base.add_uv_sphere("Knob", 0.10, (0, 0, 0.54), m_band, scale=(1.0, 0.85, 0.9), segs=12, rings=8)
    base.add_beveled_box("Collar", (0.20, 0.14, 0.12), (0, 0, 0.02), m_band, bevel_w=0.035)
    base.add_beveled_box("Scoop", (0.36, 0.11, 0.44), (0, -0.02, -0.24), m_head, bevel_w=0.05)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.rotation_euler.y += math.radians(32)
    render_ui_icon("ui_icon_shovel.png", cam_dist=1.84, yaw_deg=10.0, pitch_deg=14.0)


# ---------------------------------------------------------------- Right layers

def build_layer_sky():
    base.clear_scene()
    m_c = base.make_mat("CloudCream", CREAM, roughness=0.80)
    m_sun = base.make_mat("SkySun", HONEY_LIGHT, roughness=0.42, emission_hex="#FFD97A", emission_strength=0.35)
    base.add_uv_sphere("Sun", 0.22, (0.26, 0.08, 0.26), m_sun, segs=14, rings=8)
    for x, y, z, r in ((0, -0.06, 0.06, 0.30), (-0.28, -0.02, -0.04, 0.22), (0.28, -0.02, -0.02, 0.23), (-0.12, -0.10, -0.12, 0.20), (0.14, -0.10, -0.12, 0.20)):
        base.add_uv_sphere(f"C_{x}_{z}", r, (x, y, z), m_c, scale=(1.12, 0.88, 0.84), segs=14, rings=9)
    render_ui_icon("ui_icon_layer_sky.png", cam_dist=1.82, yaw_deg=8.0, pitch_deg=10.0)


def build_layer_surface():
    base.clear_scene()
    m_tr = base.make_mat("Tr", WARM_BROWN, roughness=0.84)
    m_g1 = base.make_mat("G1", LEAF, roughness=0.76)
    m_g2 = base.make_mat("G2", LEAF_LIGHT, roughness=0.74)
    m_soil = base.make_mat("Soil", "#C99E73", roughness=0.85)
    m_flower = base.make_mat("Flower", CREAM, roughness=0.62)
    m_flower_c = base.make_mat("FlowerCenter", HONEY, roughness=0.5)
    base.add_beveled_cyl("Trunk", 0.10, 0.085, 0.36, (0, 0, -0.28), m_tr, verts=10, bevel_w=0.025)
    base.add_uv_sphere("F1", 0.36, (0, 0, 0.02), m_g1, scale=(1.12, 1.0, 0.78), segs=14, rings=9)
    base.add_uv_sphere("F2", 0.28, (0, 0, 0.28), m_g2, scale=(1.06, 1.0, 0.82), segs=14, rings=9)
    base.add_uv_sphere("F3", 0.18, (0, 0, 0.48), m_g2, segs=12, rings=8)
    base.add_uv_sphere("Soil", 0.42, (0, 0, -0.46), m_soil, scale=(1.15, 0.9, 0.32), segs=16, rings=9)
    base.add_uv_sphere("Flower", 0.07, (0.26, -0.16, -0.30), m_flower, segs=10, rings=6)
    base.add_uv_sphere("FlowerC", 0.04, (0.26, -0.22, -0.30), m_flower_c, segs=8, rings=5)
    render_ui_icon("ui_icon_layer_surface.png", cam_dist=1.80, yaw_deg=12.0, pitch_deg=14.0)


def build_layer_under():
    base.clear_scene()
    m_soil = base.make_mat("DirtDome", "#9C7A59", roughness=0.86)
    m_c1 = base.make_mat("CrysMain", AMETHYST, roughness=0.24, emission_hex="#B7A4FF", emission_strength=0.40)
    m_c2 = base.make_mat("CrysSub", AMETHYST_LIGHT, roughness=0.22, emission_hex="#D9CEFF", emission_strength=0.32)
    m_gold = base.make_mat("GoldFleck", HONEY_LIGHT, roughness=0.35)
    base.add_uv_sphere("Dome", 0.56, (0, 0.08, -0.32), m_soil, scale=(1.15, 0.9, 0.62), segs=18, rings=10)
    base.add_beveled_cyl("C1", 0.19, 0.03, 0.78, (0, -0.02, 0.08), m_c1, verts=6, bevel_w=0.02)
    base.add_beveled_cyl("C2", 0.14, 0.025, 0.52, (-0.22, -0.06, -0.02), m_c2, verts=6, bevel_w=0.018, rot=(0, -26, 12))
    base.add_beveled_cyl("C3", 0.13, 0.025, 0.48, (0.23, 0.02, -0.04), m_c2, verts=6, bevel_w=0.018, rot=(0, 27, -10))
    base.add_uv_sphere("Fleck1", 0.045, (-0.32, -0.26, -0.30), m_gold, segs=8, rings=5)
    base.add_uv_sphere("Fleck2", 0.035, (0.34, -0.23, -0.26), m_gold, segs=8, rings=5)
    render_ui_icon("ui_icon_layer_under.png", cam_dist=1.82, yaw_deg=14.0, pitch_deg=16.0)


# ---------------------------------------------------------------- Extras

def build_shelf():
    base.clear_scene()
    m_wood = base.make_mat("ShelfWood", "#C99B62", roughness=0.78)
    m_wood_d = base.make_mat("ShelfWoodDark", WARM_BROWN, roughness=0.80)
    m_leaf = base.make_mat("ShelfBottleGreen", LEAF, roughness=0.20)
    m_honey = base.make_mat("ShelfBottleHoney", HONEY, roughness=0.20)
    m_cork = base.make_mat("ShelfCork", WOOD, roughness=0.80)
    base.add_beveled_box("Back", (1.00, 0.10, 0.86), (0, 0.16, 0.06), m_wood_d, bevel_w=0.05)
    base.add_beveled_box("Plank", (1.12, 0.44, 0.14), (0, 0.0, -0.42), m_wood, bevel_w=0.05)
    # two plump mini bottles on the shelf
    base.add_beveled_cyl("BottleG", 0.16, 0.19, 0.36, (-0.26, 0.0, -0.18), m_leaf, verts=16, bevel_w=0.05)
    base.add_beveled_cyl("NeckG", 0.07, 0.075, 0.14, (-0.26, 0.0, 0.05), m_leaf, verts=12, bevel_w=0.025)
    base.add_beveled_cyl("CorkG", 0.06, 0.065, 0.10, (-0.26, 0.0, 0.15), m_cork, verts=12, bevel_w=0.02)
    base.add_beveled_cyl("BottleH", 0.15, 0.20, 0.42, (0.24, 0.0, -0.15), m_honey, verts=16, bevel_w=0.05)
    base.add_beveled_cyl("NeckH", 0.07, 0.075, 0.12, (0.24, 0.0, 0.10), m_honey, verts=12, bevel_w=0.025)
    base.add_beveled_cyl("CorkH", 0.06, 0.065, 0.10, (0.24, 0.0, 0.20), m_cork, verts=12, bevel_w=0.02)
    render_ui_icon("ui_icon_shelf.png", cam_dist=1.80, yaw_deg=10.0, pitch_deg=10.0)


def build_seal():
    base.clear_scene()
    m_glass = base.make_mat("SealGlass", "#BFE3EC", roughness=0.16)
    m_cork = base.make_mat("SealCork", WOOD, roughness=0.82)
    m_wax = base.make_mat("SealWax", HONEY, roughness=0.45, emission_hex="#F5BC5E", emission_strength=0.12)
    m_leaf = base.make_mat("SealLeaf", LEAF, roughness=0.48)
    base.add_beveled_cyl("Body", 0.34, 0.36, 0.54, (0, 0, -0.14), m_glass, verts=18, bevel_w=0.08)
    base.add_beveled_cyl("Neck", 0.16, 0.17, 0.20, (0, 0, 0.22), m_glass, verts=14, bevel_w=0.04)
    base.add_beveled_cyl("Cork", 0.13, 0.15, 0.20, (0, 0, 0.38), m_cork, verts=14, bevel_w=0.035)
    base.add_uv_sphere("Wax", 0.15, (0, -0.28, -0.10), m_wax, scale=(1.0, 0.40, 1.0), segs=14, rings=8)
    base.add_uv_sphere("TinyLeaf", 0.07, (0.07, -0.32, -0.02), m_leaf, scale=(1.4, 0.4, 0.7), rot=(0, 28, 0), segs=10, rings=6)
    render_ui_icon("ui_icon_seal.png", cam_dist=1.80, yaw_deg=12.0, pitch_deg=12.0)


def build_reset():
    base.clear_scene()
    m_ring = base.make_mat("ResetRing", HONEY, roughness=0.48)
    m_head = base.make_mat("ResetHead", LEAF, roughness=0.50)
    # torus lies flat in XY; rotate 90° about X so it faces the camera in XZ
    base.add_torus("Ring", 0.36, 0.075, (0, 0, 0), m_ring, maj_segs=24, min_segs=10, rot=(90, 0, 0))
    base.add_uv_sphere("ArrowHead", 0.13, (0.30, 0, 0.34), m_head, scale=(1.25, 0.8, 0.95), rot=(0, -42, 0), segs=12, rings=8)
    render_ui_icon("ui_icon_reset.png", cam_dist=1.84, yaw_deg=6.0, pitch_deg=8.0)


def build_lock():
    base.clear_scene()
    m_body = base.make_mat("LockBody", HONEY, roughness=0.46)
    m_shackle = base.make_mat("LockShackle", WARM_BROWN, roughness=0.42, metallic=0.2)
    m_hole = base.make_mat("LockHole", INK, roughness=0.6)
    base.add_beveled_box("Body", (0.62, 0.30, 0.48), (0, 0, -0.04), m_body, bevel_w=0.09)
    base.add_torus("Shackle", 0.19, 0.06, (0, 0, 0.24), m_shackle, maj_segs=18, min_segs=8, rot=(90, 0, 0))
    base.add_uv_sphere("Hole", 0.075, (0, -0.16, -0.02), m_hole, scale=(1.0, 0.4, 1.15), segs=10, rings=6)
    render_ui_icon("ui_icon_lock.png", cam_dist=1.82, yaw_deg=10.0, pitch_deg=10.0)


if __name__ == "__main__":
    print("=== Rendering 17 Stitch 3D Clay UI Icons via Blender 4.2 ===")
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
    build_shelf()
    build_seal()
    build_reset()
    build_lock()
    print("=== Done rendering 17 Stitch 3D Clay UI Icons! ===")

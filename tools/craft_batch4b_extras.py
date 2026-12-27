"""
Batch 4b — Sculpted Plump Blue Fish Snack, Glowing Lantern, Mossy Rock & Crisp Glossy Water Icon
(All rendered cleanly in live Blender 4.2 Cycles AgX!)
"""

import math
import os
import sys
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc


def build_snack_fish():
    """Adorable plump sky-blue clay fish matching the reference concept art's bottom-right snack slot!"""
    mc.clean_scene_keep_mcp()
    m_blue = mc.make_mat("FishBlue", "#70BEEA", roughness=0.38, coat=0.40)
    m_belly = mc.make_mat("FishBelly", "#C8ECFF", roughness=0.42, coat=0.30)
    m_fin = mc.make_mat("FishFin", "#54A4D8", roughness=0.45, coat=0.35)
    m_eye = mc.make_mat("FishEye", "#1E2832", roughness=0.08, coat=0.85)
    m_shine = mc.make_mat("FishShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.5)

    # Plump tapered fish body oriented along X (head at -X, tail at +X) so 3/4 icon faces charmingly left like reference!
    mc.add_sphere("FishBody", 0.36, (-0.04, 0.0, 0.24), m_blue, scale=(1.42, 0.66, 0.82), segs=22, rings=16)
    mc.add_sphere("FishBelly", 0.26, (-0.06, -0.02, 0.16), m_belly, scale=(1.32, 0.64, 0.62), segs=18, rings=12)

    # Cute forked tail fin (+X)
    mc.add_sphere("TailTop", 0.16, (0.50, 0.0, 0.34), m_fin, scale=(1.22, 0.26, 0.88), rot=(0, -28, 0), segs=14, rings=10)
    mc.add_sphere("TailBot", 0.15, (0.50, 0.0, 0.15), m_fin, scale=(1.18, 0.26, 0.84), rot=(0, 28, 0), segs=14, rings=10)

    # Dorsal fin on top & cute side pectoral fins
    mc.add_sphere("DorsalFin", 0.14, (0.04, 0.0, 0.50), m_fin, scale=(1.45, 0.24, 0.78), rot=(0, 14, 0), segs=14, rings=10)
    for sy in (-1, 1):
        mc.add_sphere(f"SideFin_{sy}", 0.10, (-0.04, sy * 0.24, 0.19), m_fin, scale=(1.15, 0.35, 0.68), rot=(sy * 28, 0, sy * -22), segs=12, rings=8)
        # Big bright glossy eye on both flanks
        mc.add_sphere(f"Eye_{sy}", 0.055, (-0.34, sy * 0.165, 0.29), m_eye, segs=12, rings=8)
        mc.add_sphere(f"Emissive_Shine_{sy}", 0.018, (-0.355, sy * 0.212, 0.31), m_shine, segs=8, rings=6)

    return mc.export_glb(
        "snack_fish.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=4200,
        icon_name="icon_snack_fish.png",
        icon_cam_dist=1.68,
        icon_yaw=4.0,
        icon_pitch=10.0,
        preview_name="p4_snack_fish.png",
        preview_yaw=4.0,
        preview_pitch=10.0,
    )


def build_lantern():
    """Storybook Japanese mossy stone & warm golden brass garden lantern (also shines clearly in Wish Bubbles!)."""
    mc.clean_scene_keep_mcp()
    m_stone = mc.make_mat("LantStone", "#9A938A", roughness=0.86)
    m_stone_dk = mc.make_mat("LantDark", "#726C65", roughness=0.88)
    m_brass = mc.make_mat("LantBrass", "#7A5E3E", roughness=0.40, metallic=0.60)
    m_glow = mc.make_mat("LantGlow", "#FFE88E", roughness=0.14, emission_hex="#FFD660", emission_strength=2.8)
    m_moss = mc.make_mat("LantMoss", "#6CA44A", roughness=0.82)

    mc.add_cyl("BaseFoot", 0.24, 0.20, 0.12, (0.0, 0.0, 0.06), m_stone_dk, segs=8, bevel_w=0.02, bevel_segs=2)
    mc.add_cyl("Pillar", 0.10, 0.088, 0.36, (0.0, 0.0, 0.28), m_stone, segs=10, bevel_w=0.015, bevel_segs=2)
    mc.add_cyl("Tray", 0.22, 0.24, 0.08, (0.0, 0.0, 0.48), m_stone_dk, segs=8, bevel_w=0.02, bevel_segs=2)
    mc.add_cyl("Emissive_Glass", 0.15, 0.16, 0.26, (0.0, 0.0, 0.64), m_glow, segs=10, bevel_w=0.015, bevel_segs=2)
    # 4 delicate brass corner bars around glowing glass
    for i in range(4):
        a = math.radians(i * 90 + 45)
        mc.add_cyl(f"Bar_{i}", 0.018, 0.018, 0.27, (math.cos(a) * 0.165, math.sin(a) * 0.165, 0.64), m_brass, segs=6, bevel_w=0.0)

    # Swooping pagoda lantern roof cap + finial + cute moss touch
    roof_prof = [(0.34, 0.0), (0.32, 0.04), (0.20, 0.15), (0.06, 0.24), (0.02, 0.28)]
    mc.add_lathe("Roof", roof_prof, (0.0, 0.0, 0.77), m_stone, segs=8)
    mc.add_sphere("Finial", 0.052, (0.0, 0.0, 1.07), m_brass, scale=(0.9, 0.9, 1.35), segs=10, rings=7)
    mc.add_sphere("MossTouch", 0.082, (-0.16, -0.10, 0.85), m_moss, scale=(1.2, 1.0, 0.52), segs=10, rings=7)

    return mc.export_glb(
        "lantern.glb",
        ground_to_zero=True,
        max_radius=0.40,
        max_tris=3800,
        icon_name="icon_lantern.png",
        icon_cam_dist=1.80,
        icon_pitch=16.0,
        preview_name="p4_lantern.png",
        preview_pitch=16.0,
    )


def render_glossy_water_drop_icon():
    """Render a luscious glossy 3D crystal-blue teardrop icon (icon_water.png) matching reference bottom dock!"""
    mc.clean_scene_keep_mcp()
    m_drop = mc.make_mat("WaterDropIcon", "#59C5F5", roughness=0.06, coat=0.95, emission_hex="#46B8EE", emission_strength=0.18)
    m_glint = mc.make_mat("WaterGlint", "#FFFFFF", roughness=0.04, emission_hex="#FFFFFF", emission_strength=1.4)

    prof = [
        (0.01, 0.0),
        (0.22, 0.04),
        (0.36, 0.16),
        (0.40, 0.34),
        (0.34, 0.54),
        (0.22, 0.74),
        (0.10, 0.92),
        (0.01, 1.06),
    ]
    mc.add_lathe("WaterDrop", prof, (0.0, 0.0, 0.0), m_drop, segs=28)
    mc.add_sphere("Emissive_Glint", 0.065, (-0.17, -0.32, 0.44), m_glint, scale=(0.55, 0.35, 1.45), rot=(-18, 22, 0), segs=12, rings=8)
    mc.add_sphere("Emissive_Glint2", 0.032, (-0.21, -0.34, 0.28), m_glint, scale=(0.65, 0.40, 0.85), segs=10, rings=6)

    mc.render_studio_image(
        os.path.join(mc.OUT_ICON_DIR, "icon_water.png"),
        res_x=192,
        res_y=192,
        samples=24,
        transparent=True,
        cam_dist=1.70,
        yaw_deg=10.0,
        pitch_deg=12.0,
    )
    mc.clean_scene_keep_mcp()
    return {"icon": "icon_water.png"}


def run_batch4b():
    res = []
    res.append(build_snack_fish())
    res.append(build_lantern())
    res.append(render_glossy_water_drop_icon())
    mc.clean_scene_keep_mcp()
    return res

"""
Batch 6 — 5 Missing Building Assets sculpted in live Blender 5.2 MCP:
  - stone_path.glb     (鹅卵石小路 — mossy stepping-stone meadow path pad)
  - wood_fence.glb     (原木小栅栏 — storybook split-rail garden fence with tiny blooms)
  - watermill.glb      (迷你水车磨坊 — charming stone millhouse + 8-paddle wooden waterwheel)
  - onsen_pool.glb     (温泉石浴池 — Japanese boulder hot-spring pool + bamboo spout + towel)
  - forest_mailbox.glb (森林小邮筒 — chubby vintage red postbox with peeking envelope & flag)
Note: -Y in Blender maps to +Z (front facing camera) in Godot glTF export.
"""

import math
import os
import sys
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc

mc.PREVIEW_DIR = "/home/jichi/.gemini/antigravity/brain/8634f980-a60c-465e-a36b-075faf8cda36/scratch/blender_previews"
os.makedirs(mc.PREVIEW_DIR, exist_ok=True)


def build_stone_path():
    mc.clean_scene_keep_mcp()
    m_moss = mc.make_mat("PathMoss", "#7EAA5A", roughness=0.88)
    m_dirt = mc.make_mat("PathDirt", "#B89D7C", roughness=0.90)
    m_stone_a = mc.make_mat("FlagStoneA", "#DDD4C6", roughness=0.82)
    m_stone_b = mc.make_mat("FlagStoneB", "#C8BFB0", roughness=0.84)
    m_stone_c = mc.make_mat("FlagStoneC", "#EAE2D4", roughness=0.80)
    m_flower = mc.make_mat("PathFlower", "#FFF8E4", roughness=0.65)
    m_fcore = mc.make_mat("PathFCore", "#F5BE4F", roughness=0.65)

    # Low soft mossy rounded cushion base so path hugs the hex ground seamlessly
    mc.add_cyl("PadDirt", 0.62, 0.58, 0.046, (0.0, 0.0, 0.023), m_dirt, segs=18, bevel_w=0.015, bevel_segs=2)
    for ti, (tx, ty, tr) in enumerate([(-0.40, -0.18, 0.19), (0.40, 0.16, 0.19), (-0.36, 0.24, 0.16), (0.36, -0.22, 0.17)]):
        mc.add_sphere(f"EdgeMoss_{ti}", tr, (tx, ty, 0.036), m_moss, scale=(1.25, 1.15, 0.28), segs=12, rings=8)

    # 9 plump hand-beveled warm cobblestones winding organically front (-Y) to back (+Y)
    stones = [
        (0.0, -0.44, 0.19, 0.13, 0.068, 8, m_stone_a),
        (-0.19, -0.26, 0.14, 0.11, 0.062, -16, m_stone_b),
        (0.14, -0.22, 0.17, 0.12, 0.066, 20, m_stone_c),
        (-0.04, -0.02, 0.23, 0.16, 0.072, -6, m_stone_a),
        (0.24, 0.04, 0.12, 0.10, 0.058, 32, m_stone_b),
        (-0.27, 0.10, 0.13, 0.10, 0.060, -28, m_stone_c),
        (0.05, 0.22, 0.19, 0.14, 0.068, 12, m_stone_a),
        (-0.15, 0.38, 0.15, 0.11, 0.062, -14, m_stone_b),
        (0.16, 0.42, 0.13, 0.10, 0.060, 24, m_stone_c),
    ]
    for si, (sx, sy, rx, ry, h, rotz, mat) in enumerate(stones):
        mc.add_sphere(
            f"Stone_{si}",
            1.0,
            (sx, sy, h * 0.45 + 0.022),
            mat,
            scale=(rx, ry, h * 0.78),
            rot=(0, 0, rotz),
            segs=14,
            rings=8,
            wobble=0.008,
            seed=700 + si,
        )

    # Tiny filler river pebbles + 3 adorable micro daisies on mossy edges
    for pi, (px, py, pr) in enumerate([(-0.34, -0.34, 0.048), (0.34, -0.10, 0.044), (0.32, 0.28, 0.050), (-0.34, 0.30, 0.042)]):
        mc.add_sphere(f"Pebble_{pi}", pr, (px, py, 0.045), m_stone_b, scale=(1.2, 0.95, 0.58), segs=10, rings=7)

    for fi, (fx, fy) in enumerate([(-0.42, -0.12), (0.40, 0.18), (-0.38, 0.22)]):
        mc.add_sphere(f"MicroPetal_{fi}", 0.044, (fx, fy, 0.095), m_flower, scale=(1.1, 1.1, 0.45), segs=9, rings=6)
        mc.add_sphere(f"MicroCore_{fi}", 0.022, (fx, fy, 0.112), m_fcore, segs=7, rings=5)

    return mc.export_glb(
        "stone_path.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=4600,
        preview_name="p6_stone_path.png",
        preview_yaw=16.0,
        preview_pitch=36.0,
    )


def build_wood_fence():
    mc.clean_scene_keep_mcp()
    m_wood_a = mc.make_mat("FenceCedarA", "#AE8059", roughness=0.86)
    m_wood_b = mc.make_mat("FenceCedarB", "#936744", roughness=0.88)
    m_cap = mc.make_mat("FenceCap", "#C6986E", roughness=0.84)
    m_moss = mc.make_mat("FenceMoss", "#6DA852", roughness=0.84)
    m_petal_r = mc.make_mat("FenceFlwR", "#EC6B60", roughness=0.62)
    m_petal_w = mc.make_mat("FenceFlwW", "#FFF6E5", roughness=0.62)
    m_core = mc.make_mat("FenceFlwCore", "#F8CB4C", roughness=0.60)
    m_stem = mc.make_mat("FenceStem", "#589B49", roughness=0.78)

    # Cozy mossy turf ribbon running along the base of the fence
    for mi, (mx, my, mr) in enumerate([(-0.44, 0.0, 0.18), (-0.12, -0.02, 0.16), (0.18, 0.02, 0.16), (0.44, -0.01, 0.18)]):
        mc.add_sphere(f"BaseTurf_{mi}", mr, (mx, my, 0.042), m_moss, scale=(1.28, 1.05, 0.36), segs=12, rings=8)

    # 3 charming chamfered vertical cedar posts slightly varied in height for handmade feel
    post_specs = [(-0.46, 0.0, 0.62, -2.0), (0.0, 0.02, 0.68, 1.5), (0.46, -0.01, 0.60, 2.5)]
    for pi, (px, py, ph, tilt) in enumerate(post_specs):
        mc.add_box(f"Post_{pi}", (0.135, 0.125, ph), (px, py, ph * 0.5 + 0.01), m_wood_a, rot=(0, tilt, 0), bevel_w=0.028, bevel_segs=2)
        mc.add_box(f"PostCap_{pi}", (0.165, 0.155, 0.055), (px, py, ph + 0.025), m_cap, rot=(0, tilt, 0), bevel_w=0.020, bevel_segs=2)

    # 2 stout rounded horizontal split rails connecting the posts + front brace slats
    for ri, (rz, rot_y) in enumerate([(0.24, 1.0), (0.48, -1.2)]):
        mc.add_box(f"Rail_{ri}", (1.14, 0.068, 0.092), (0.0, -0.068, rz), m_wood_b, rot=(0, rot_y, 0), bevel_w=0.024, bevel_segs=2)

    # Small peg nails at each rail intersection for storybook craft detail
    for px in (-0.46, 0.0, 0.46):
        for rz in (0.24, 0.48):
            mc.add_sphere(f"Peg_{px:+.2f}_{rz:.2f}", 0.018, (px, -0.106, rz), m_cap, segs=8, rings=6)

    # Cute moss cap on middle post & miniature flowers nestled in front of the fence
    mc.add_sphere("PostMoss", 0.062, (0.04, 0.02, 0.72), m_moss, scale=(1.2, 1.0, 0.46), segs=10, rings=7)
    for fi, (fx, fy, fh, pmat) in enumerate([(-0.28, -0.16, 0.18, m_petal_r), (0.24, -0.17, 0.16, m_petal_w), (0.34, -0.13, 0.13, m_petal_r)]):
        mc.add_cyl(f"FStem_{fi}", 0.012, 0.010, fh, (fx, fy, fh * 0.5 + 0.03), m_stem, segs=6, bevel_w=0.0)
        mc.add_sphere(f"FCore_{fi}", 0.028, (fx, fy, fh + 0.04), m_core, segs=8, rings=6)
        for k in range(5):
            a = (k / 5.0) * math.tau
            mc.add_sphere(f"FPet_{fi}_{k}", 0.030, (fx + math.cos(a) * 0.040, fy + math.sin(a) * 0.040, fh + 0.035), pmat, scale=(1.2, 0.9, 0.45), rot=(0, 0, math.degrees(a)), segs=8, rings=5)

    return mc.export_glb(
        "wood_fence.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=4600,
        preview_name="p6_wood_fence.png",
        preview_yaw=20.0,
        preview_pitch=16.0,
    )


def build_watermill():
    mc.clean_scene_keep_mcp()
    m_stone = mc.make_mat("MillStone", "#B8AEA4", roughness=0.88)
    m_plaster = mc.make_mat("MillPlaster", "#F6EAD7", roughness=0.86)
    m_roof = mc.make_mat("MillRoof", "#C46B50", roughness=0.80)
    m_roof_dk = mc.make_mat("MillRoofEdge", "#9E4F38", roughness=0.84)
    m_wood = mc.make_mat("MillWood", "#8C5E3C", roughness=0.86)
    m_wood_lt = mc.make_mat("MillWoodLt", "#B27E52", roughness=0.84)
    m_moss = mc.make_mat("MillMoss", "#6BA652", roughness=0.84)
    m_water = mc.make_mat("MillWater", "#63C6DF", roughness=0.06, coat=0.75, alpha=0.86)
    m_foam = mc.make_mat("MillFoam", "#ECFBFF", roughness=0.22, alpha=0.88)
    m_win = mc.make_mat("MillWindow", "#F5D98E", roughness=0.24, coat=0.55)

    # Cozy mossy plinth + splashing stream trough on the right (+X) side
    mc.add_cyl("MillBase", 0.56, 0.54, 0.08, (0.0, 0.0, 0.04), m_moss, segs=18, bevel_w=0.02, bevel_segs=2)
    mc.add_box("StreamTrough", (0.28, 0.72, 0.11), (0.34, 0.0, 0.065), m_stone, bevel_w=0.025, bevel_segs=2)
    mc.add_box("StreamWater", (0.20, 0.66, 0.08), (0.34, 0.0, 0.085), m_water, bevel_w=0.015, bevel_segs=1)
    for fi, (fx, fy) in enumerate([(0.34, -0.22), (0.34, -0.06), (0.34, 0.14)]):
        mc.add_sphere(f"Foam_{fi}", 0.062, (fx, fy, 0.128), m_foam, scale=(1.25, 1.0, 0.32), segs=9, rings=6)

    # Main stone lower foundation + cozy cream plaster upper millhouse shifted left (-X)
    mc.add_box("StoneBase", (0.58, 0.56, 0.30), (-0.10, 0.02, 0.22), m_stone, bevel_w=0.032, bevel_segs=2)
    mc.add_box("UpperWall", (0.54, 0.52, 0.38), (-0.10, 0.02, 0.52), m_plaster, bevel_w=0.030, bevel_segs=2)

    # Cute overhanging pitched clay-tile roof + ridge beam + stone chimney
    for side in (-1, 1):
        mc.add_box(
            f"RoofSlope_{side}",
            (0.42, 0.68, 0.085),
            (-0.10 + side * 0.165, 0.02, 0.80),
            m_roof,
            rot=(0.0, side * 36.0, 0.0),
            bevel_w=0.022,
            bevel_segs=2,
        )
    mc.add_box("RoofGable", (0.46, 0.44, 0.14), (-0.10, 0.02, 0.70), m_plaster, rot=(0, 0, 0), bevel_w=0.016, bevel_segs=1)
    mc.add_cyl("RoofRidge", 0.048, 0.048, 0.72, (-0.10, 0.02, 0.925), m_roof_dk, segs=10, rot=(90, 0, 0), bevel_w=0.015, bevel_segs=2)
    mc.add_box("Chimney", (0.14, 0.14, 0.26), (-0.26, 0.16, 0.92), m_stone, bevel_w=0.020, bevel_segs=2)
    mc.add_sphere("RoofMoss", 0.095, (-0.26, -0.14, 0.855), m_moss, scale=(1.35, 1.0, 0.40), rot=(0, -36, 0), segs=10, rings=7)

    # Cute wooden arched front door + timber window frame facing -Y
    mc.add_box("DoorFrame", (0.20, 0.06, 0.28), (-0.16, -0.255, 0.22), m_wood, bevel_w=0.018, bevel_segs=2)
    mc.add_box("DoorPanel", (0.15, 0.05, 0.24), (-0.16, -0.270, 0.21), m_wood_lt, bevel_w=0.015, bevel_segs=1)
    mc.add_sphere("DoorKnob", 0.018, (-0.115, -0.30, 0.21), m_win, segs=8, rings=6)

    mc.add_box("WindowFrame", (0.18, 0.05, 0.16), (-0.06, -0.245, 0.54), m_wood, bevel_w=0.012, bevel_segs=1)
    mc.add_box("WindowGlass", (0.13, 0.05, 0.11), (-0.06, -0.258, 0.54), m_win, bevel_w=0.008, bevel_segs=1)
    mc.add_box("WindowCrossH", (0.14, 0.02, 0.018), (-0.06, -0.285, 0.54), m_wood, bevel_w=0.0)
    mc.add_box("WindowCrossV", (0.018, 0.02, 0.12), (-0.06, -0.285, 0.54), m_wood, bevel_w=0.0)

    # Hero 8-paddle wooden waterwheel mounted on the right wall (+X) rotating over the stream trough!
    wx, wy, wz = 0.30, 0.02, 0.42
    mc.add_cyl("WheelAxle", 0.052, 0.052, 0.32, (0.20, wy, wz), m_wood, segs=10, rot=(0, 90, 0), bevel_w=0.010, bevel_segs=1)
    for ox in (-0.055, 0.055):
        mc.add_torus(f"WheelRim_{ox:+.3f}", 0.28, 0.028, (wx + ox, wy, wz), m_wood, maj_segs=20, min_segs=8, rot=(0, 90, 0))
    for k in range(8):
        ang = (k / 8.0) * math.tau
        sy = wy + math.cos(ang) * 0.155
        sz = wz + math.sin(ang) * 0.155
        mc.add_box(f"Spoke_{k}", (0.032, 0.29, 0.036), (wx, sy, sz), m_wood_lt, rot=(math.degrees(ang), 0, 0), bevel_w=0.006, bevel_segs=1)
        py = wy + math.cos(ang) * 0.315
        pz = wz + math.sin(ang) * 0.315
        mc.add_box(f"Paddle_{k}", (0.155, 0.088, 0.026), (wx, py, pz), m_wood_lt, rot=(math.degrees(ang) + 90.0, 0, 0), bevel_w=0.006, bevel_segs=1)

    return mc.export_glb(
        "watermill.glb",
        ground_to_zero=True,
        max_radius=0.72,
        max_tris=8200,
        preview_name="p6_watermill.png",
        preview_yaw=34.0,
        preview_pitch=18.0,
    )


def build_onsen_pool():
    mc.clean_scene_keep_mcp()
    m_stone_a = mc.make_mat("OnsenRockA", "#B7AFA6", roughness=0.86)
    m_stone_b = mc.make_mat("OnsenRockB", "#9A938A", roughness=0.88)
    m_stone_c = mc.make_mat("OnsenRockC", "#CBC3B8", roughness=0.84)
    m_moss = mc.make_mat("OnsenMoss", "#6BA652", roughness=0.84)
    m_water = mc.make_mat("OnsenPoolWater", "#6FD8E5", roughness=0.06, coat=0.80, alpha=0.84)
    m_foam = mc.make_mat("OnsenPoolFoam", "#F0FDFF", roughness=0.18, alpha=0.86)
    m_bamboo = mc.make_mat("OnsenBamboo", "#8BB45A", roughness=0.68)
    m_towel = mc.make_mat("OnsenTowel", "#FFF7E8", roughness=0.86)
    m_petal = mc.make_mat("OnsenPoolPetal", "#FFB8D0", roughness=0.58)
    m_steam = mc.make_mat("OnsenPoolSteam", "#FFFFFF", roughness=0.92, alpha=0.45)

    # Low stone basin interior + shimmering aqua hot-spring surface
    mc.add_cyl("BasinFloor", 0.56, 0.54, 0.14, (0.0, 0.0, 0.07), m_stone_b, segs=22, bevel_w=0.02, bevel_segs=2)
    mc.add_cyl("PoolWater", 0.48, 0.48, 0.06, (0.0, 0.0, 0.155), m_water, segs=24, bevel_w=0.008, bevel_segs=1)
    mc.add_torus("RippleA", 0.34, 0.013, (0.0, 0.0, 0.190), m_foam, maj_segs=24, min_segs=6, scale=(1.0, 1.0, 0.25))
    mc.add_torus("RippleB", 0.18, 0.012, (0.02, 0.06, 0.192), m_foam, maj_segs=18, min_segs=6, scale=(1.0, 1.0, 0.25))

    # 12 natural rounded Japanese river boulders ringing the pool + cozy moss patches
    mats = [m_stone_a, m_stone_b, m_stone_c]
    for i in range(12):
        a = (i / 12.0) * math.tau
        rad_r = 0.51 + (0.04 if i % 3 == 0 else 0.0)
        rx, ry = math.cos(a) * rad_r, math.sin(a) * rad_r
        bh = 0.24 if (2 <= i <= 5) else 0.18
        mc.add_ico(
            f"Boulder_{i}",
            0.165,
            (rx, ry, bh * 0.55),
            mats[i % 3],
            scale=(1.18, 1.02, bh / 0.24 * 0.78),
            rot=(0, 0, math.degrees(a) + 90),
            subdiv=2,
            wobble=0.016,
            seed=760 + i,
        )
    for mi, (mx, my, mz) in enumerate([(-0.44, 0.28, 0.22), (0.46, 0.18, 0.20), (-0.18, 0.50, 0.24)]):
        mc.add_sphere(f"RimMoss_{mi}", 0.095, (mx, my, mz), m_moss, scale=(1.2, 1.0, 0.48), segs=10, rings=7)

    # Charming bamboo water spout (shishi-odoshi) on the back edge pointing straight forward (-Y) into pool
    mc.add_cyl("BambooPost", 0.048, 0.054, 0.46, (-0.06, 0.48, 0.24), m_bamboo, segs=10, bevel_w=0.008, bevel_segs=1)
    mc.add_cyl("BambooSpout", 0.038, 0.036, 0.38, (-0.06, 0.32, 0.40), m_bamboo, segs=10, rot=(104, 0, 0), bevel_w=0.008, bevel_segs=1)
    pour_pts = [
        (Vector((-0.06, 0.15, 0.355)), 0.022),
        (Vector((-0.06, 0.09, 0.29)), 0.020),
        (Vector((-0.06, 0.05, 0.185)), 0.018),
    ]
    mc.add_tube("WaterPour", pour_pts, m_water, segs=8)

    # Neatly folded cream onsen towel resting on front-right flat rock + floating sakura petals + organic steam wisps
    mc.add_box("TowelBase", (0.20, 0.14, 0.048), (0.42, -0.32, 0.225), m_towel, rot=(0, 0, -32), bevel_w=0.018, bevel_segs=2)
    mc.add_box("TowelFold", (0.19, 0.13, 0.038), (0.42, -0.32, 0.260), m_towel, rot=(0, 0, -32), bevel_w=0.015, bevel_segs=2)

    for pi, (px, py, rz) in enumerate([(-0.24, -0.18, 22), (0.20, -0.12, -38), (0.18, 0.22, 66), (-0.28, 0.14, 128)]):
        mc.add_sphere(f"SakuraPetal_{pi}", 0.036, (px, py, 0.194), m_petal, scale=(1.4, 0.9, 0.22), rot=(0, 0, rz), segs=8, rings=5)

    for si, (sx, sy, sz, sr, scl) in enumerate([
        (-0.26, 0.18, 0.34, 0.072, (1.15, 0.95, 0.85)),
        (-0.30, 0.22, 0.44, 0.088, (1.08, 0.92, 0.96)),
        (-0.20, 0.24, 0.56, 0.068, (1.05, 0.95, 1.02)),
        (0.24, 0.14, 0.36, 0.070, (1.12, 0.92, 0.88)),
        (0.29, 0.20, 0.48, 0.082, (1.05, 0.92, 0.96)),
    ]):
        mc.add_sphere(f"Steam_{si}", sr, (sx, sy, sz), m_steam, scale=scl, segs=12, rings=8)

    return mc.export_glb(
        "onsen_pool.glb",
        ground_to_zero=True,
        max_radius=0.72,
        max_tris=7600,
        preview_name="p6_onsen_pool.png",
        preview_yaw=20.0,
        preview_pitch=24.0,
    )


def build_forest_mailbox():
    mc.clean_scene_keep_mcp()
    m_post = mc.make_mat("MailPost", "#8C5F3D", roughness=0.88)
    m_stone = mc.make_mat("MailStone", "#A69E95", roughness=0.86)
    m_moss = mc.make_mat("MailMoss", "#6BA652", roughness=0.84)
    m_red = mc.make_mat("MailRed", "#DC4848", roughness=0.48, coat=0.35)
    m_red_dk = mc.make_mat("MailRedDk", "#B03234", roughness=0.52, coat=0.25)
    m_brass = mc.make_mat("MailBrass", "#E6BC5A", roughness=0.32, metallic=0.55)
    m_env = mc.make_mat("MailEnvelope", "#FFF8EA", roughness=0.76)
    m_wax = mc.make_mat("MailWax", "#E45A62", roughness=0.45)
    m_flower = mc.make_mat("MailFlw", "#FFE680", roughness=0.65)

    # Mossy stone collar base + stout wooden post
    mc.add_cyl("StoneCollar", 0.28, 0.24, 0.10, (0.0, 0.0, 0.05), m_stone, segs=12, bevel_w=0.025, bevel_segs=2)
    mc.add_sphere("MossTuftL", 0.12, (-0.18, -0.10, 0.055), m_moss, scale=(1.25, 1.05, 0.50), segs=11, rings=7)
    mc.add_sphere("MossTuftR", 0.11, (0.18, -0.06, 0.050), m_moss, scale=(1.20, 1.0, 0.48), segs=11, rings=7)
    mc.add_box("Post", (0.13, 0.13, 0.60), (0.0, 0.0, 0.36), m_post, bevel_w=0.026, bevel_segs=2)
    mc.add_box("Bracket", (0.28, 0.32, 0.06), (0.0, -0.02, 0.64), m_post, bevel_w=0.016, bevel_segs=2)

    # Chubby vintage curved-top red postbox body facing -Y
    mc.add_box("BoxBody", (0.38, 0.50, 0.26), (0.0, -0.02, 0.78), m_red, bevel_w=0.030, bevel_segs=2)
    mc.add_cyl("BoxRoof", 0.19, 0.19, 0.50, (0.0, -0.02, 0.90), m_red, segs=18, rot=(90, 0, 0), bevel_w=0.022, bevel_segs=2)
    mc.add_box("BoxDoorLip", (0.34, 0.044, 0.25), (0.0, -0.274, 0.79), m_red_dk, bevel_w=0.014, bevel_segs=1)
    mc.add_cyl("BoxDoorArch", 0.165, 0.165, 0.040, (0.0, -0.272, 0.90), m_red_dk, segs=16, rot=(90, 0, 0), bevel_w=0.010, bevel_segs=1)

    # Brass mail slot + round handle knob + peeking cream envelope with red wax seal!
    mc.add_box("MailSlot", (0.22, 0.035, 0.048), (0.0, -0.292, 0.88), m_brass, bevel_w=0.008, bevel_segs=1)
    mc.add_sphere("HandleKnob", 0.032, (0.0, -0.305, 0.74), m_brass, segs=10, rings=7)
    mc.add_box("Envelope", (0.18, 0.13, 0.020), (0.0, -0.355, 0.90), m_env, rot=(14, -8, 12), bevel_w=0.005, bevel_segs=1)
    mc.add_sphere("WaxSeal", 0.022, (0.0, -0.375, 0.916), m_wax, scale=(1.0, 1.0, 0.45), segs=9, rings=6)

    # Raised golden-brass mail flag on the right side (+X)
    mc.add_cyl("FlagPole", 0.016, 0.016, 0.30, (0.225, -0.06, 0.92), m_brass, segs=8, bevel_w=0.0)
    mc.add_box("FlagBlade", (0.028, 0.14, 0.10), (0.225, -0.10, 1.05), m_brass, bevel_w=0.008, bevel_segs=1)
    mc.add_sphere("FlagBase", 0.032, (0.225, -0.06, 0.78), m_brass, segs=9, rings=6)

    # Cute buttercup flowers at the stone base
    for fi, (fx, fy) in enumerate([(-0.22, -0.16), (0.20, -0.14)]):
        mc.add_sphere(f"BaseFlw_{fi}", 0.042, (fx, fy, 0.10), m_flower, scale=(1.0, 1.0, 0.55), segs=9, rings=6)

    return mc.export_glb(
        "forest_mailbox.glb",
        ground_to_zero=True,
        max_radius=0.52,
        max_tris=5400,
        preview_name="p6_forest_mailbox.png",
        preview_yaw=28.0,
        preview_pitch=14.0,
    )


def run_batch6():
    res = []
    for fn in (
        build_stone_path,
        build_wood_fence,
        build_watermill,
        build_onsen_pool,
        build_forest_mailbox,
    ):
        res.append(fn())
    mc.clean_scene_keep_mcp()
    return res

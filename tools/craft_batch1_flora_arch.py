"""
Batch 1 (Refined) — Hero Flora & Storybook Architecture sculpted in live Blender 4.2 MCP:
  - Smooth subdiv=2 organic clay puffs, 80+ blossom clusters on sakura, drooping scalloped pine fronds,
    shingled mossy fairytale treehouse with balcony handrail, storybook cottage, smooth multi-curve campfire.
"""

import math
import random
import os
import sys
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc


def build_sakura_tree():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("SakuraBark", "#7A523D", roughness=0.88)
    m_bark_dk = mc.make_mat("SakuraBarkDark", "#5D3C2B", roughness=0.90)
    m_moss = mc.make_mat("SakuraMoss", "#6DA148", roughness=0.82)
    m_pink_deep = mc.make_mat("SakuraDeep", "#E884AA", roughness=0.70)
    m_pink_mid = mc.make_mat("SakuraMid", "#F8AECB", roughness=0.66)
    m_pink_lt = mc.make_mat("SakuraLight", "#FDD4E4", roughness=0.62)
    m_pink_cream = mc.make_mat("SakuraCream", "#FFEEF4", roughness=0.58)
    m_petal = mc.make_mat("SakuraPetal", "#FFB4D0", roughness=0.52)

    # 1. Sculptural gently S-curved gnarled trunk
    trunk_pts = [
        (Vector((0.0, 0.0, 0.0)), 0.175),
        (Vector((0.02, -0.01, 0.22)), 0.135),
        (Vector((0.05, 0.01, 0.48)), 0.108),
        (Vector((0.03, 0.03, 0.74)), 0.090),
        (Vector((-0.01, 0.02, 0.98)), 0.068),
    ]
    mc.add_tube("Trunk", trunk_pts, m_bark, segs=14, twist_wobble=0.035, seed=11)

    # 5 organic spreading roots gripping earth
    for idx, (ang, r_len) in enumerate([(0.2, 0.35), (1.45, 0.32), (2.75, 0.36), (4.05, 0.31), (5.3, 0.33)]):
        ca, sa = math.cos(ang), math.sin(ang)
        root_pts = [
            (Vector((ca * 0.08, sa * 0.08, 0.20)), 0.070),
            (Vector((ca * r_len * 0.55, sa * r_len * 0.55, 0.08)), 0.048),
            (Vector((ca * r_len, sa * r_len, 0.018)), 0.024),
        ]
        mc.add_tube(f"Root_{idx}", root_pts, m_bark_dk, segs=10)

    # Smooth mossy cushions around roots (subdiv=2!)
    for i, (mx, my, mr) in enumerate([(-0.18, 0.14, 0.10), (0.20, -0.10, 0.095), (0.04, 0.22, 0.085)]):
        mc.add_ico(f"RootMoss_{i}", mr, (mx, my, 0.042), m_moss, scale=(1.25, 1.12, 0.52), subdiv=2, wobble=0.012, seed=i + 4)

    # 5 graceful curved primary boughs + forked secondary twigs
    bough_specs = [
        [(0.02, 0.02, 0.76, 0.066), (-0.28, -0.14, 1.02, 0.046), (-0.60, -0.22, 1.18, 0.024)],
        [(0.02, 0.02, 0.80, 0.064), (0.30, -0.12, 1.05, 0.044), (0.62, -0.18, 1.22, 0.024)],
        [(0.01, 0.03, 0.84, 0.058), (-0.20, 0.28, 1.12, 0.040), (-0.42, 0.48, 1.30, 0.022)],
        [(0.01, 0.02, 0.86, 0.056), (0.24, 0.26, 1.14, 0.038), (0.48, 0.44, 1.32, 0.022)],
        [(-0.01, 0.01, 0.94, 0.050), (0.02, -0.04, 1.24, 0.034), (0.04, -0.02, 1.48, 0.018)],
    ]
    for bi, pts in enumerate(bough_specs):
        pr = [(Vector((x, y, z)), r) for (x, y, z, r) in pts]
        mc.add_tube(f"Bough_{bi}", pr, m_bark, segs=10, twist_wobble=0.025, seed=20 + bi)

    # Lush airy cloud of 84 smooth subdiv=2 blossom clusters (no sharp polygon edges!)
    rng = random.Random(2026)
    mats = [m_pink_deep, m_pink_mid, m_pink_lt, m_pink_cream]

    cloud_centers = [
        (Vector((-0.58, -0.20, 1.22)), 0.30),
        (Vector((0.60, -0.16, 1.25)), 0.31),
        (Vector((-0.38, 0.44, 1.30)), 0.29),
        (Vector((0.46, 0.40, 1.33)), 0.30),
        (Vector((0.02, -0.34, 1.26)), 0.27),
        (Vector((0.02, 0.04, 1.54)), 0.35),
        (Vector((-0.28, -0.02, 1.45)), 0.27),
        (Vector((0.30, 0.06, 1.46)), 0.28),
        (Vector((-0.14, 0.34, 1.44)), 0.25),
        (Vector((0.18, -0.26, 1.38)), 0.25),
    ]

    puff_idx = 0
    for c_pos, c_rad in cloud_centers:
        mc.add_sphere(
            f"BlossomCore_{puff_idx}",
            c_rad * 0.72,
            c_pos,
            m_pink_mid,
            scale=(1.15, 1.06, 0.72),
            segs=14,
            rings=9,
            wobble=0.024,
            seed=100 + puff_idx,
        )
        puff_idx += 1
        for k in range(7):
            a = (k / 7.0) * math.tau + rng.uniform(-0.22, 0.22)
            elev = rng.uniform(-0.09, 0.16)
            off = Vector((math.cos(a) * c_rad * 0.72, math.sin(a) * c_rad * 0.72, elev))
            p_pos = c_pos + off
            r_sub = c_rad * rng.uniform(0.36, 0.52)
            h_norm = max(0.0, min(1.0, (p_pos.z - 1.08) / 0.60))
            mat = mats[0] if h_norm < 0.28 else (mats[1] if h_norm < 0.56 else (mats[2] if h_norm < 0.82 else mats[3]))
            mc.add_sphere(
                f"BlossomPuff_{puff_idx}",
                r_sub,
                p_pos,
                mat,
                scale=(rng.uniform(0.95, 1.22), rng.uniform(0.92, 1.16), rng.uniform(0.68, 0.88)),
                segs=12,
                rings=8,
                wobble=0.014,
                seed=200 + puff_idx,
            )
            puff_idx += 1

    # 8 delicate falling cherry blossom petals
    petal_spots = [
        (-0.34, -0.28, 0.88, (22, 15, 40)),
        (0.36, -0.22, 0.78, (-18, 28, 12)),
        (-0.18, -0.36, 0.62, (32, -12, 70)),
        (0.24, -0.32, 0.50, (-25, 18, 110)),
        (-0.42, 0.10, 0.74, (14, -30, 20)),
        (0.45, 0.12, 0.92, (28, 22, -45)),
        (0.06, -0.40, 0.36, (10, 25, 85)),
        (-0.08, -0.24, 0.96, (-16, -24, 55)),
    ]
    for pi, (px, py, pz, rot) in enumerate(petal_spots):
        mc.add_sphere(f"FallingPetal_{pi}", 0.035, (px, py, pz), m_petal, scale=(1.45, 0.85, 0.22), rot=rot, segs=8, rings=5)

    return mc.export_glb(
        "sakura_tree.glb",
        ground_to_zero=True,
        max_radius=0.98,
        max_tris=9500,
        icon_name="icon_sakura_tree.png",
        icon_cam_dist=1.82,
        icon_pitch=18.0,
        preview_name="p1_sakura_tree.png",
        preview_pitch=14.0,
    )


def build_pine():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("PineBark", "#6E4A32", roughness=0.88)
    m_g_deep = mc.make_mat("PineDeep", "#356938", roughness=0.80)
    m_g_mid = mc.make_mat("PineMid", "#4D8947", roughness=0.78)
    m_g_top = mc.make_mat("PineTop", "#6BA856", roughness=0.75)
    m_moss = mc.make_mat("PineMoss", "#78B256", roughness=0.82)
    m_metal = mc.make_mat("LanternBrass", "#6E553C", roughness=0.38, metallic=0.60)
    m_glow = mc.make_mat("LanternGlow", "#FFE48A", roughness=0.14, emission_hex="#FFD25A", emission_strength=2.6)

    def add_single_pine(prefix, tx, ty, sc, yaw_deg, with_lantern=False):
        trunk_pts = [
            (Vector((tx, ty, 0.0)), 0.125 * sc),
            (Vector((tx + 0.01 * sc, ty, 0.28 * sc)), 0.095 * sc),
            (Vector((tx, ty + 0.01 * sc, 0.58 * sc)), 0.070 * sc),
        ]
        mc.add_tube(f"{prefix}_Trunk", trunk_pts, m_bark, segs=12)

        # 4 drooping scalloped 7-lobe evergreen bough tiers (8 profile rings for velvety soft clay drape!)
        tiers = [
            (0.32 * sc, 0.48 * sc, 0.48 * sc, m_g_deep, 0.22, 0.0),
            (0.64 * sc, 0.40 * sc, 0.46 * sc, m_g_mid, 0.21, 26.0),
            (0.95 * sc, 0.31 * sc, 0.42 * sc, m_g_mid, 0.19, 52.0),
            (1.22 * sc, 0.21 * sc, 0.36 * sc, m_g_top, 0.16, 18.0),
        ]
        for ti, (tz, r_bot, h, mat, lobe_amp, twist) in enumerate(tiers):
            prof = [
                (0.02 * sc, 0.04 * sc),
                (r_bot * 0.78, -0.02 * sc),
                (r_bot * 0.98, -0.05 * sc),
                (r_bot * 1.02, 0.02 * sc),
                (r_bot * 0.85, h * 0.26),
                (r_bot * 0.62, h * 0.54),
                (r_bot * 0.32, h * 0.82),
                (0.015 * sc, h),
            ]
            tier_obj = mc.add_lathe(
                f"{prefix}_Tier_{ti}",
                prof,
                (tx, ty, tz),
                mat,
                segs=28,
                cap_bottom=True,
                cap_top=True,
                lobe_count=7,
                lobe_amp=lobe_amp,
            )
            tier_obj.rotation_euler.z = math.radians(yaw_deg + twist)
            mc.add_clay_wobble(tier_obj, amp=0.009 * sc, freq=5.2, seed=ti * 13 + int(sc * 10), lock_bottom=False)

        mc.add_sphere(f"{prefix}_Tip", 0.055 * sc, (tx, ty, 1.58 * sc), m_g_top, scale=(0.82, 0.82, 1.38), segs=12, rings=8)

        if with_lantern:
            # Hang cute golden glowing lantern clearly visible beneath the outer front-left bough!
            mc.add_hanging_lantern(f"{prefix}_Lantern", (tx - 0.38 * sc, ty - 0.22 * sc, 0.48 * sc), m_metal, m_glow, scale=0.88 * sc)

    add_single_pine("HeroPine", -0.05, 0.05, 1.06, 10.0, with_lantern=True)
    add_single_pine("SidePineA", 0.33, -0.18, 0.72, 48.0, with_lantern=False)
    add_single_pine("SidePineB", -0.30, -0.20, 0.58, 85.0, with_lantern=False)

    for i, (mx, my, mr) in enumerate([(0.04, -0.28, 0.115), (-0.28, 0.18, 0.105), (0.28, 0.18, 0.095)]):
        mc.add_ico(f"PineMoss_{i}", mr, (mx, my, 0.042), m_moss, scale=(1.25, 1.08, 0.52), subdiv=2, wobble=0.010, seed=50 + i)

    return mc.export_glb(
        "pine.glb",
        ground_to_zero=True,
        max_radius=0.86,
        max_tris=8200,
        icon_name="icon_pine.png",
        icon_cam_dist=1.80,
        icon_pitch=18.0,
        preview_name="p1_pine.png",
        preview_pitch=15.0,
    )


def build_spirit_treehouse():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("THBark", "#724C34", roughness=0.88)
    m_wood_lt = mc.make_mat("THWoodLt", "#C89560", roughness=0.82)
    m_wood_dk = mc.make_mat("THWoodDk", "#8A5A36", roughness=0.85)
    m_plaster = mc.make_mat("THWall", "#F0DCB4", roughness=0.84)
    m_roof_a = mc.make_mat("THRoofA", "#B27042", roughness=0.80)
    m_roof_b = mc.make_mat("THRoofB", "#945934", roughness=0.82)
    m_moss = mc.make_mat("THMoss", "#64A344", roughness=0.80)
    m_moss_lt = mc.make_mat("THMossLt", "#80BC56", roughness=0.76)
    m_glow = mc.make_mat("THGlow", "#FFE68F", roughness=0.14, emission_hex="#FFD562", emission_strength=2.6)
    m_metal = mc.make_mat("THBrass", "#6E5238", roughness=0.38, metallic=0.62)
    m_bloom = mc.make_mat("THBloom", "#F7A6BE", roughness=0.58)

    # 1. Ancient gnarly trunk + 4 wooden support stilts
    mc.add_tube(
        "MainTrunk",
        [(Vector((0.0, 0.06, 0.0)), 0.26), (Vector((0.0, 0.05, 0.34)), 0.21), (Vector((0.0, 0.04, 0.62)), 0.25)],
        m_bark,
        segs=14,
        twist_wobble=0.04,
        seed=7,
    )
    for i, (sx, sy) in enumerate([(-0.44, -0.34), (0.44, -0.34), (-0.44, 0.34), (0.44, 0.34)]):
        mc.add_tube(
            f"Stilt_{i}",
            [(Vector((sx * 1.08, sy * 1.08, 0.0)), 0.048), (Vector((sx, sy, 0.60)), 0.042)],
            m_wood_dk,
            segs=9,
        )

    # 2. Elevated timber deck + posts + continuous curved wooden balcony handrail!
    mc.add_cyl("DeckBase", 0.62, 0.64, 0.10, (0.0, 0.0, 0.60), m_wood_lt, segs=18, bevel_w=0.025, bevel_segs=2)
    mc.add_torus("DeckRim", 0.61, 0.032, (0.0, 0.0, 0.64), m_wood_dk, maj_segs=24, min_segs=8)

    rail_angles = [a for a in range(-54, 238, 28)]
    rail_pts = []
    for idx, deg in enumerate(rail_angles):
        rad = math.radians(deg)
        rx, ry = math.cos(rad) * 0.56, math.sin(rad) * 0.56
        mc.add_cyl(f"Post_{idx}", 0.024, 0.022, 0.22, (rx, ry, 0.74), m_wood_dk, segs=8, bevel_w=0.005, bevel_segs=1)
        rail_pts.append((Vector((rx, ry, 0.84)), 0.022))
    mc.add_tube("BalconyHandrail", rail_pts, m_wood_lt, segs=8)

    # Miniature front wooden staircase with steps & twin handrails (-Y front!)
    for step_i in range(5):
        t = step_i / 4.0
        sy = -0.56 - t * 0.26
        sz = 0.55 - t * 0.46
        mc.add_box(f"Stair_{step_i}", (0.28, 0.10, 0.035), (0.0, sy, sz), m_wood_lt, bevel_w=0.008, bevel_segs=1)
    for side in (-0.15, 0.15):
        mc.add_tube(
            f"StairRail_{side:+.2f}",
            [(Vector((side, -0.54, 0.66)), 0.022), (Vector((side, -0.84, 0.14)), 0.022)],
            m_wood_dk,
            segs=8,
        )

    # 3. Cozy timber-framed octagonal treehouse cottage body
    mc.add_cyl("CabinBody", 0.42, 0.45, 0.50, (0.0, 0.04, 0.89), m_plaster, segs=8, rot=(0, 0, 22.5), bevel_w=0.03, bevel_segs=2)
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        mc.add_cyl(f"Stud_{i}", 0.026, 0.026, 0.52, (math.cos(a) * 0.43, 0.04 + math.sin(a) * 0.43, 0.89), m_wood_dk, segs=8, bevel_w=0.004, bevel_segs=1)

    # Arched timber front doorway
    mc.add_box("DoorFrame", (0.22, 0.06, 0.30), (0.0, -0.37, 0.80), m_wood_dk, bevel_w=0.012, bevel_segs=1)
    mc.add_box("DoorLeaf", (0.16, 0.065, 0.26), (0.0, -0.38, 0.79), m_wood_lt, bevel_w=0.010, bevel_segs=1)
    mc.add_sphere("DoorArch", 0.082, (0.0, -0.38, 0.91), m_wood_lt, scale=(1.0, 0.42, 1.0), segs=12, rings=7)
    mc.add_sphere("DoorKnob", 0.018, (0.048, -0.415, 0.80), m_metal, segs=8, rings=5)

    # 4 warm glowing mullioned cottage windows
    for wi, deg in enumerate([-135, -45, 180, 0]):
        rad = math.radians(deg)
        wx, wy = math.cos(rad) * 0.42, 0.04 + math.sin(rad) * 0.42
        rot_z = deg + 90
        mc.add_box(f"WinFrame_{wi}", (0.19, 0.055, 0.19), (wx, wy, 0.92), m_wood_dk, rot=(0, 0, rot_z), bevel_w=0.010, bevel_segs=1)
        mc.add_box(f"Emissive_WinGlass_{wi}", (0.14, 0.062, 0.14), (wx, wy, 0.92), m_glow, rot=(0, 0, rot_z), bevel_w=0.005, bevel_segs=1)
        mc.add_box(f"WinMullV_{wi}", (0.018, 0.072, 0.15), (wx, wy, 0.92), m_wood_dk, rot=(0, 0, rot_z), bevel_w=0.002, bevel_segs=1)
        mc.add_box(f"WinMullH_{wi}", (0.15, 0.072, 0.018), (wx, wy, 0.92), m_wood_dk, rot=(0, 0, rot_z), bevel_w=0.002, bevel_segs=1)

    # 4. Sculpted overlapping 4-tier scalloped shingled fairy roof (rich layered shingle bands!)
    shingle_tiers = [
        (1.12, 0.66, 0.48, 0.24, m_roof_a, 14, 0.055, 0.0),
        (1.32, 0.53, 0.36, 0.24, m_roof_b, 12, 0.055, 15.0),
        (1.52, 0.40, 0.22, 0.24, m_roof_a, 10, 0.050, 0.0),
        (1.72, 0.25, 0.02, 0.28, m_roof_b, 8, 0.040, 22.0),
    ]
    for si, (sz, rb, rt, sh, mat, lobes, amp, rot_z) in enumerate(shingle_tiers):
        prof = [
            (rb * 0.72, 0.0),
            (rb, -0.025),
            (rb * 0.96, 0.03),
            ((rb + rt) * 0.52, sh * 0.50),
            (rt, sh),
        ]
        st_obj = mc.add_lathe(f"RoofBand_{si}", prof, (0.0, 0.04, sz), mat, segs=lobes * 3, lobe_count=lobes, lobe_amp=amp)
        st_obj.rotation_euler.z = math.radians(rot_z)
    mc.add_sphere("RoofFinial", 0.065, (0.0, 0.04, 2.02), m_wood_dk, scale=(0.82, 0.82, 1.40), segs=12, rings=8)

    # Lush draped mossy blanket pillows hugging roof slopes (smooth subdiv=2!)
    moss_garland = [
        (-0.34, -0.18, 1.32, 0.14, m_moss),
        (-0.22, -0.28, 1.38, 0.12, m_moss_lt),
        (-0.44, -0.04, 1.24, 0.13, m_moss_lt),
        (0.32, -0.22, 1.30, 0.14, m_moss),
        (0.42, -0.06, 1.24, 0.12, m_moss_lt),
        (0.02, 0.34, 1.42, 0.16, m_moss),
        (-0.24, 0.22, 1.54, 0.14, m_moss_lt),
        (0.22, 0.18, 1.56, 0.13, m_moss),
        (-0.08, -0.18, 1.66, 0.13, m_moss_lt),
        (0.12, -0.12, 1.72, 0.11, m_moss),
        (-0.02, 0.12, 1.80, 0.11, m_moss_lt),
    ]
    for mi, (mx, my, mz, mr, mat) in enumerate(moss_garland):
        mc.add_sphere(f"RoofMoss_{mi}", mr, (mx, my, mz), mat, scale=(1.22, 1.12, 0.62), segs=12, rings=8, wobble=0.014, seed=80 + mi)

    for bi, (bx, by, bz) in enumerate([(-0.32, -0.28, 1.35), (0.34, -0.26, 1.34), (-0.06, -0.24, 1.70), (0.16, -0.16, 1.76)]):
        mc.add_sphere(f"RoofBloom_{bi}", 0.036, (bx, by, bz), m_bloom, segs=8, rings=5)

    # 2 hanging warm golden brass lanterns
    mc.add_hanging_lantern("THLanternL", (-0.54, -0.24, 1.14), m_metal, m_glow, scale=0.82)
    mc.add_hanging_lantern("THLanternR", (0.54, -0.24, 1.14), m_metal, m_glow, scale=0.82)

    return mc.export_glb(
        "spirit_treehouse.glb",
        ground_to_zero=True,
        max_radius=0.88,
        max_tris=9200,
        preview_name="p1_spirit_treehouse.png",
        preview_pitch=14.0,
    )


def build_cabin():
    mc.clean_scene_keep_mcp()
    m_wall = mc.make_mat("CabinWall", "#F5E7CC", roughness=0.84)
    m_wood = mc.make_mat("CabinTimber", "#8B5B38", roughness=0.85)
    m_door = mc.make_mat("CabinDoor", "#B67A4B", roughness=0.82)
    m_roof_a = mc.make_mat("RoofTileA", "#DC6D4B", roughness=0.74)
    m_roof_b = mc.make_mat("RoofTileB", "#C5563B", roughness=0.76)
    m_stone = mc.make_mat("FoundationStone", "#9E948A", roughness=0.86)
    m_glow = mc.make_mat("CabinGlow", "#FFE285", roughness=0.14, emission_hex="#FFD059", emission_strength=2.5)
    m_leaf = mc.make_mat("BoxLeaf", "#5EA248", roughness=0.80)
    m_flw = mc.make_mat("BoxFlower", "#F27B8E", roughness=0.60)
    m_metal = mc.make_mat("CabinKnob", "#D4A44C", roughness=0.35, metallic=0.65)

    # 1. Smooth cobblestone foundation skirt (subdiv=2!)
    for i in range(14):
        a = (i / 14.0) * math.tau
        rx, ry = math.cos(a) * 0.44, math.sin(a) * 0.38
        mc.add_ico(f"Stone_{i}", 0.088, (rx, ry, 0.05), m_stone, scale=(1.15, 0.94, 0.72), subdiv=2, wobble=0.010, seed=i + 3)

    # 2. Rounded plaster body + timber corner beams + eaves
    body = mc.add_box("Body", (0.82, 0.70, 0.56), (0.0, 0.0, 0.34), m_wall, bevel_w=0.045, bevel_segs=2)
    mc.add_clay_wobble(body, amp=0.007, freq=5.5, seed=19, lock_bottom=True)

    for sx in (-0.39, 0.39):
        for sy in (-0.33, 0.33):
            mc.add_box(f"Beam_{sx:+.1f}_{sy:+.1f}", (0.065, 0.065, 0.58), (sx, sy, 0.35), m_wood, bevel_w=0.012, bevel_segs=1)
    mc.add_box("EaveBeamF", (0.86, 0.06, 0.06), (0.0, -0.34, 0.60), m_wood, bevel_w=0.010, bevel_segs=1)
    mc.add_box("EaveBeamB", (0.86, 0.06, 0.06), (0.0, 0.34, 0.60), m_wood, bevel_w=0.010, bevel_segs=1)

    for gx in (-0.39, 0.39):
        mc.add_box(f"GableA_{gx:+.1f}", (0.055, 0.56, 0.14), (gx, 0.0, 0.66), m_wall, bevel_w=0.01, bevel_segs=1)
        mc.add_box(f"GableB_{gx:+.1f}", (0.055, 0.34, 0.14), (gx, 0.0, 0.78), m_wall, bevel_w=0.01, bevel_segs=1)
        mc.add_box(f"GableC_{gx:+.1f}", (0.055, 0.14, 0.10), (gx, 0.0, 0.88), m_wall, bevel_w=0.01, bevel_segs=1)

    # 3. Watertight pitched roof base + individual overlapping terracotta clay tiles
    slope_ang = 36.0
    mc.add_box("RoofPlateF", (1.03, 0.60, 0.065), (0.0, -0.22, 0.785), m_roof_b, rot=(slope_ang, 0, 0), bevel_w=0.016, bevel_segs=2)
    mc.add_box("RoofPlateB", (1.03, 0.60, 0.065), (0.0, 0.22, 0.785), m_roof_b, rot=(-slope_ang, 0, 0), bevel_w=0.016, bevel_segs=2)
    mc.add_cyl("RoofRidge", 0.066, 0.066, 1.07, (0.0, 0.0, 0.97), m_roof_a, segs=14, rot=(0, 90, 0), bevel_w=0.018, bevel_segs=2)

    for side_sign in (-1, 1):
        for row in range(4):
            t = row / 3.0
            dist_slope = 0.09 + t * 0.40
            ry = side_sign * math.cos(math.radians(slope_ang)) * dist_slope
            rz = 0.96 - math.sin(math.radians(slope_ang)) * dist_slope + 0.028
            n_cols = 7
            for col in range(n_cols):
                rx = -0.42 + (col / (n_cols - 1)) * 0.84 + (0.025 if row % 2 == 1 else 0.0)
                if abs(rx) > 0.46:
                    continue
                t_mat = m_roof_a if (row + col) % 2 == 0 else m_roof_b
                mc.add_box(
                    f"Tile_{side_sign}_{row}_{col}",
                    (0.132, 0.140, 0.034),
                    (rx, ry, rz),
                    t_mat,
                    rot=(-side_sign * slope_ang, 0, 0),
                    bevel_w=0.012,
                    bevel_segs=1,
                )

    mc.add_box("Chimney", (0.16, 0.16, 0.38), (0.28, 0.18, 0.99), m_stone, bevel_w=0.024, bevel_segs=2)
    mc.add_box("ChimneyCap", (0.21, 0.21, 0.062), (0.28, 0.18, 1.19), m_roof_b, bevel_w=0.016, bevel_segs=1)

    # 4. Arched timber door + paned glowing windows + flowerbox + smooth garden bushes
    mc.add_box("DoorFrame", (0.22, 0.06, 0.34), (-0.16, -0.35, 0.24), m_wood, bevel_w=0.012, bevel_segs=1)
    mc.add_box("DoorWood", (0.17, 0.065, 0.30), (-0.16, -0.36, 0.23), m_door, bevel_w=0.010, bevel_segs=1)
    mc.add_sphere("DoorArch", 0.085, (-0.16, -0.36, 0.37), m_door, scale=(1.0, 0.42, 0.95), segs=12, rings=7)
    mc.add_sphere("Knob", 0.018, (-0.105, -0.395, 0.24), m_metal, segs=8, rings=5)

    for wname, wpos, wrot in [
        ("Front", (0.19, -0.355, 0.34), (0, 0, 0)),
        ("Left", (-0.415, 0.0, 0.34), (0, 0, 90)),
        ("Right", (0.415, 0.0, 0.34), (0, 0, 90)),
    ]:
        mc.add_box(f"WinF_{wname}", (0.22, 0.055, 0.21), wpos, m_wood, rot=wrot, bevel_w=0.010, bevel_segs=1)
        mc.add_box(f"Emissive_WinG_{wname}", (0.17, 0.065, 0.16), wpos, m_glow, rot=wrot, bevel_w=0.005, bevel_segs=1)
        mc.add_box(f"WinMV_{wname}", (0.018, 0.075, 0.17), wpos, m_wood, rot=wrot, bevel_w=0.002, bevel_segs=1)
        mc.add_box(f"WinMH_{wname}", (0.18, 0.075, 0.018), wpos, m_wood, rot=wrot, bevel_w=0.002, bevel_segs=1)

    mc.add_box("FlowerBox", (0.24, 0.09, 0.07), (0.19, -0.39, 0.20), m_wood, bevel_w=0.012, bevel_segs=1)
    for fi, fx in enumerate([0.13, 0.19, 0.25]):
        mc.add_sphere(f"BoxBush_{fi}", 0.044, (fx, -0.40, 0.25), m_leaf, segs=10, rings=6)
        mc.add_sphere(f"BoxFlw_{fi}", 0.026, (fx, -0.42, 0.278), m_flw, segs=8, rings=5)

    mc.add_ico("SideBushL", 0.125, (-0.48, -0.26, 0.105), m_leaf, scale=(1.1, 1.0, 0.82), subdiv=2, wobble=0.012, seed=91)
    mc.add_ico("SideBushR", 0.105, (0.48, -0.24, 0.092), m_leaf, scale=(1.0, 1.1, 0.85), subdiv=2, wobble=0.012, seed=92)

    return mc.export_glb(
        "cabin.glb",
        ground_to_zero=True,
        max_radius=0.80,
        max_tris=7800,
        icon_name="icon_cabin.png",
        icon_cam_dist=1.82,
        icon_pitch=22.0,
        preview_name="p1_cabin.png",
        preview_pitch=18.0,
    )


def build_campfire():
    mc.clean_scene_keep_mcp()
    m_stone_a = mc.make_mat("HearthStoneA", "#9E958C", roughness=0.86)
    m_stone_b = mc.make_mat("HearthStoneB", "#7F7770", roughness=0.88)
    m_log = mc.make_mat("FireLog", "#7D4E32", roughness=0.86)
    m_ember = mc.make_mat("Ember", "#E8380C", roughness=0.22, emission_hex="#FF440A", emission_strength=1.8)
    m_flame_out = mc.make_mat("FlameOut", "#F2580E", roughness=0.18, emission_hex="#FF5A10", emission_strength=1.7)
    m_flame_mid = mc.make_mat("FlameMid", "#FFA018", roughness=0.14, emission_hex="#FFA61A", emission_strength=2.0)
    m_flame_core = mc.make_mat("FlameCore", "#FFF090", roughness=0.10, emission_hex="#FFE870", emission_strength=2.4)

    # 1. Smooth clay hearth stone circle (subdiv=2!)
    rng = random.Random(77)
    for i in range(9):
        a = (i / 9.0) * math.tau + rng.uniform(-0.08, 0.08)
        r = 0.42 + rng.uniform(-0.025, 0.025)
        mat = m_stone_a if i % 2 == 0 else m_stone_b
        mc.add_sphere(
            f"Stone_{i}",
            rng.uniform(0.105, 0.132),
            (math.cos(a) * r, math.sin(a) * r, 0.065),
            mat,
            scale=(rng.uniform(1.0, 1.28), rng.uniform(0.86, 1.08), rng.uniform(0.62, 0.78)),
            rot=(0, 0, math.degrees(a)),
            segs=14,
            rings=9,
            wobble=0.012,
            seed=70 + i,
        )

    # 2. Glowing ember mound + 6 wooden logs
    mc.add_sphere("Emissive_EmberBed", 0.24, (0.0, 0.0, 0.065), m_ember, scale=(1.1, 1.05, 0.36), segs=14, rings=9, wobble=0.016, seed=5)
    for i in range(6):
        a = (i / 6.0) * math.tau + 0.2
        ca, sa = math.cos(a), math.sin(a)
        pts = [
            (Vector((ca * 0.35, sa * 0.35, 0.072)), 0.055),
            (Vector((ca * 0.14, sa * 0.14, 0.155)), 0.050),
            (Vector((-ca * 0.06, -sa * 0.06, 0.225)), 0.044),
        ]
        mc.add_tube(f"Log_{i}", pts, m_log, segs=10)

    # 3. Silky-smooth 8-ring curved multi-tongue clay flames!
    def add_smooth_flame(name, base_xy, height, rad, lean_xy, mat):
        bx, by = base_xy
        lx, ly = lean_xy
        pts = []
        steps = 8
        for s in range(steps + 1):
            t = s / steps
            sway = math.sin(t * math.pi * 1.4) * 0.45 + (t * t) * 0.65
            px = bx + lx * sway
            py = by + ly * sway
            pz = 0.13 + height * t
            # Bulge softly at t=0.22, taper gracefully to rounded flame tip
            r_prof = rad * math.sin(min(1.0, t * 0.88 + 0.12) * math.pi) ** 0.72 * (1.0 - 0.88 * t * t) + 0.010
            pts.append((Vector((px, py, pz)), max(0.008, r_prof)))
        mc.add_tube(name, pts, mat, segs=14, cap_start=True, cap_end=True)

    add_smooth_flame("Emissive_FlameCore", (0.0, -0.01), 0.36, 0.11, (0.02, -0.02), m_flame_core)
    add_smooth_flame("Emissive_FlameMidA", (-0.06, 0.03), 0.50, 0.115, (-0.07, 0.04), m_flame_mid)
    add_smooth_flame("Emissive_FlameMidB", (0.07, -0.03), 0.46, 0.105, (0.07, -0.04), m_flame_mid)
    add_smooth_flame("Emissive_FlameOutA", (0.0, 0.06), 0.62, 0.125, (-0.06, 0.07), m_flame_out)
    add_smooth_flame("Emissive_FlameOutB", (-0.11, -0.06), 0.42, 0.095, (-0.10, -0.05), m_flame_out)
    add_smooth_flame("Emissive_FlameOutC", (0.11, 0.05), 0.40, 0.090, (0.09, 0.06), m_flame_out)

    for si, (sx, sy, sz) in enumerate([(-0.14, -0.04, 0.70), (0.12, 0.08, 0.76), (-0.03, 0.12, 0.84), (0.08, -0.11, 0.64)]):
        mc.add_sphere(f"Emissive_Spark_{si}", 0.022, (sx, sy, sz), m_flame_core, segs=8, rings=6)

    return mc.export_glb(
        "campfire.glb",
        ground_to_zero=True,
        max_radius=0.64,
        max_tris=6400,
        icon_name="icon_campfire.png",
        icon_cam_dist=1.85,
        icon_pitch=26.0,
        preview_name="p1_campfire.png",
        preview_pitch=20.0,
    )


def run_batch1():
    res = []
    res.append(build_sakura_tree())
    res.append(build_pine())
    res.append(build_spirit_treehouse())
    res.append(build_cabin())
    res.append(build_campfire())
    mc.clean_scene_keep_mcp()
    return res

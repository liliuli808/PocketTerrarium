"""
Batch 3 — Hero Sky, Lake Bridge, Underground & Flower Assets sculpted in live Blender 4.2 MCP:
  - floating_cloud.glb (+ icon_floating_cloud.png): billowing 13-puff cloud + glossy blue raindrops
  - mini_balloon.glb (+ icon_mini_balloon.png): 12-gore coral-pink & cream striped hot air balloon + wicker basket
  - sky_island.glb (+ icon_sky_island.png): organic mossy floating crag boulder + hanging dew drops
  - forest_lake.glb: turquoise lake + storybook arched timber plank footbridge + reeds & pebbles
  - underground_spring.glb (+ icon_underground_spring.png): glowing cyan pool + central glowing geyser spout + pebbles + cave flowers
  - glow_crystal.glb (+ icon_glow_crystal.png): faceted amethyst crystal spires on mossy rock
  - root_burrow.glb (+ icon_root_burrow.png): twisted root cave arch + warm lantern mushrooms
  - flower_red / flower_pink / flower_white / star_rose
"""

import math
import random
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc


def build_floating_cloud():
    mc.clean_scene_keep_mcp()
    m_top = mc.make_mat("CloudTop", "#FFFDFB", roughness=0.86)
    m_bot = mc.make_mat("CloudSoft", "#EFEAF4", roughness=0.88)
    m_drop = mc.make_mat("RainDrop", "#68C8FA", roughness=0.06, alpha=0.88, coat=0.85, emission_hex="#7BD6FF", emission_strength=0.45)

    # 13 billowing soft pillowy cumulus puffs raised nicely so raindrops dangle cleanly above z=0!
    zc = 0.62
    puffs = [
        ((0.0, 0.0, zc + 0.14), 0.28, (1.12, 0.96, 0.96), m_top),
        ((-0.24, -0.02, zc + 0.06), 0.22, (1.08, 0.95, 0.90), m_top),
        ((0.25, -0.02, zc + 0.08), 0.23, (1.08, 0.95, 0.92), m_top),
        ((-0.44, 0.0, zc - 0.04), 0.18, (1.12, 0.94, 0.84), m_bot),
        ((0.46, 0.0, zc - 0.03), 0.18, (1.12, 0.94, 0.84), m_bot),
        ((-0.14, 0.04, zc - 0.06), 0.20, (1.15, 0.98, 0.78), m_bot),
        ((0.16, 0.04, zc - 0.06), 0.20, (1.15, 0.98, 0.78), m_bot),
        ((0.0, -0.14, zc + 0.02), 0.19, (1.10, 0.88, 0.88), m_top),
        ((-0.26, -0.11, zc - 0.03), 0.15, (1.05, 0.88, 0.84), m_top),
        ((0.26, -0.11, zc - 0.02), 0.15, (1.05, 0.88, 0.84), m_top),
        ((0.0, 0.14, zc + 0.02), 0.18, (1.12, 0.88, 0.86), m_bot),
        ((-0.14, 0.02, zc + 0.22), 0.18, (1.05, 0.92, 0.88), m_top),
        ((0.14, 0.02, zc + 0.20), 0.17, (1.05, 0.92, 0.88), m_top),
    ]
    for i, (pos, rad, scl, mat) in enumerate(puffs):
        mc.add_sphere(f"CloudPuff_{i}", rad, pos, mat, scale=scl, segs=16, rings=11, wobble=0.008, seed=30 + i)

    # 8 sculpted glossy sky-blue teardrop raindrops suspended gently beneath the cloud!
    drop_prof = [
        (0.004, 0.0),
        (0.032, 0.015),
        (0.042, 0.045),
        (0.034, 0.082),
        (0.018, 0.118),
        (0.003, 0.142),
    ]
    drop_spots = [
        (-0.34, -0.04, 0.26),
        (-0.18, -0.06, 0.14),
        (0.0, -0.05, 0.24),
        (0.18, -0.06, 0.12),
        (0.34, -0.04, 0.26),
        (-0.26, 0.05, 0.04),
        (0.08, 0.04, 0.02),
        (0.26, 0.05, 0.22),
    ]
    for di, (dx, dy, dz) in enumerate(drop_spots):
        mc.add_lathe(f"RainDrop_{di}", drop_prof, (dx, dy, dz), m_drop, segs=12)

    return mc.export_glb(
        "floating_cloud.glb",
        ground_to_zero=True,
        max_radius=0.72,
        max_tris=5600,
        icon_name="icon_floating_cloud.png",
        icon_cam_dist=1.80,
        icon_pitch=16.0,
        preview_name="p3_floating_cloud.png",
        preview_pitch=12.0,
    )


def build_mini_balloon():
    """Authentic 12-gore scalloped coral-pink & cream striped hot air balloon with woven wicker basket & glowing burner!"""
    mc.clean_scene_keep_mcp()
    m_pink = mc.make_mat("BalloonPink", "#F2999B", roughness=0.62)
    m_cream = mc.make_mat("BalloonCream", "#FFF6EA", roughness=0.64)
    m_gold = mc.make_mat("BalloonGold", "#D8A554", roughness=0.45, metallic=0.35)
    m_wicker = mc.make_mat("WickerBasket", "#B88450", roughness=0.86)
    m_wicker_dk = mc.make_mat("WickerRim", "#8D5E34", roughness=0.88)
    m_rope = mc.make_mat("BalloonRope", "#8E6D4C", roughness=0.86)
    m_burner = mc.make_mat("BurnerFlame", "#FFD86B", roughness=0.14, emission_hex="#FFCA48", emission_strength=2.8)

    # Classic hot air balloon silhouette profile [(r, z)] above z=0.44
    prof = [
        (0.115, 0.44),
        (0.175, 0.54),
        (0.275, 0.68),
        (0.365, 0.84),
        (0.415, 1.00),
        (0.412, 1.15),
        (0.358, 1.29),
        (0.252, 1.40),
        (0.120, 1.47),
        (0.012, 1.495),
    ]

    # Build 12 distinct scalloped vertical gores alternating coral-pink and warm cream!
    n_gores = 12
    sub_per_gore = 4
    for g in range(n_gores):
        mat = m_pink if g % 2 == 0 else m_cream
        a0 = (g / n_gores) * math.tau
        a1 = ((g + 1) / n_gores) * math.tau
        bm = bmesh.new()
        grid_v = []
        for ri, (r_base, z_val) in enumerate(prof):
            row = []
            for s in range(sub_per_gore + 1):
                u = s / sub_per_gore
                ang = a0 + (a1 - a0) * u
                # Pillowy outward scallop bulge in middle of each gore!
                bulge = 1.0 + 0.055 * math.sin(u * math.pi)
                r_eff = r_base * bulge
                row.append(bm.verts.new((math.cos(ang) * r_eff, math.sin(ang) * r_eff, z_val)))
            grid_v.append(row)
        for ri in range(len(prof) - 1):
            for s in range(sub_per_gore):
                bm.faces.new((grid_v[ri][s], grid_v[ri][s + 1], grid_v[ri + 1][s + 1], grid_v[ri + 1][s]))
        mc.link_mesh_obj(f"BalloonGore_{g}", bm, mat, loc=(0, 0, 0), smooth=True)

    # Top crown cap & lower throat collar ring + glowing warm burner flame inside throat
    mc.add_sphere("TopCap", 0.055, (0.0, 0.0, 1.495), m_gold, scale=(1.0, 1.0, 0.45), segs=12, rings=8)
    mc.add_torus("ThroatRing", 0.118, 0.022, (0.0, 0.0, 0.44), m_gold, maj_segs=20, min_segs=8)
    mc.add_sphere("Emissive_Burner", 0.068, (0.0, 0.0, 0.40), m_burner, scale=(0.88, 0.88, 1.28), segs=12, rings=8)

    # 4 delicate suspension cords connecting throat collar down to wicker basket corners
    for i in range(4):
        a = math.radians(i * 90 + 45)
        p_top = Vector((math.cos(a) * 0.112, math.sin(a) * 0.112, 0.44))
        p_bot = Vector((math.cos(a) * 0.118, math.sin(a) * 0.118, 0.19))
        mc.add_tube(f"Rope_{i}", [(p_top, 0.008), (p_bot, 0.007)], m_rope, segs=6)

    # Woven wicker basket with thick braided rim & banded rings
    mc.add_cyl("BasketBody", 0.105, 0.132, 0.18, (0.0, 0.0, 0.10), m_wicker, segs=16, bevel_w=0.022, bevel_segs=2)
    mc.add_torus("BasketRimTop", 0.132, 0.022, (0.0, 0.0, 0.185), m_wicker_dk, maj_segs=18, min_segs=8)
    mc.add_torus("BasketBandMid", 0.120, 0.012, (0.0, 0.0, 0.115), m_wicker_dk, maj_segs=18, min_segs=6)
    mc.add_torus("BasketBandBot", 0.108, 0.014, (0.0, 0.0, 0.045), m_wicker_dk, maj_segs=18, min_segs=6)

    return mc.export_glb(
        "mini_balloon.glb",
        ground_to_zero=True,
        max_radius=0.52,
        max_tris=6800,
        icon_name="icon_mini_balloon.png",
        icon_cam_dist=1.80,
        icon_pitch=14.0,
        preview_name="p3_mini_balloon.png",
        preview_pitch=12.0,
    )


def build_sky_island():
    """Organic mossy floating crag boulder (straight from reference!) with soft moss cap, little pebbles & hanging dew."""
    mc.clean_scene_keep_mcp()
    m_rock_a = mc.make_mat("IslandRockA", "#9E9589", roughness=0.88)
    m_rock_b = mc.make_mat("IslandRockB", "#827A70", roughness=0.90)
    m_moss_a = mc.make_mat("IslandMossA", "#6EA74A", roughness=0.82)
    m_moss_b = mc.make_mat("IslandMossB", "#88BC5A", roughness=0.80)
    m_drop = mc.make_mat("IslandDew", "#4AC8F8", roughness=0.10, alpha=0.88, coat=0.80, emission_hex="#46C8FA", emission_strength=0.75)
    m_gold = mc.make_mat("IslandAccent", "#E8B84E", roughness=0.45)
    m_star_crys = mc.make_mat("IslandStarCrys", "#64D8FF", roughness=0.14, coat=0.85, emission_hex="#54D2FF", emission_strength=0.95)
    m_star_gold = mc.make_mat("IslandStarGold", "#FFD45A", roughness=0.16, coat=0.80, emission_hex="#FFCA46", emission_strength=1.05)

    # Organic craggy sculpted boulder cluster (flattened softly on top z≈0.36 so star_owl perches naturally!)
    boulders = [
        ((0.0, 0.0, 0.19), 0.36, (1.28, 1.06, 0.56), m_rock_a, 11),
        ((-0.26, -0.06, 0.17), 0.24, (1.15, 0.96, 0.64), m_rock_b, 12),
        ((0.28, 0.04, 0.18), 0.25, (1.12, 0.98, 0.62), m_rock_a, 13),
        ((0.04, 0.02, 0.06), 0.22, (1.10, 0.92, 0.58), m_rock_b, 14),
        ((-0.14, 0.14, 0.16), 0.20, (1.12, 1.05, 0.60), m_rock_a, 15),
        ((0.16, -0.14, 0.15), 0.19, (1.08, 0.94, 0.56), m_rock_b, 16),
    ]
    for i, (pos, rad, scl, mat, sd) in enumerate(boulders):
        mc.add_ico(f"Crag_{i}", rad, pos, mat, scale=scl, subdiv=2, wobble=0.028, seed=sd)

    # Velvety moss pillows & tiny sprouting leaves draping the top & sides
    moss_spots = [
        ((0.0, 0.0, 0.35), 0.26, (1.35, 1.12, 0.32), m_moss_a, 21),
        ((-0.28, -0.04, 0.31), 0.16, (1.20, 1.05, 0.42), m_moss_b, 22),
        ((0.28, 0.02, 0.32), 0.17, (1.18, 1.02, 0.42), m_moss_a, 23),
        ((-0.08, -0.18, 0.28), 0.13, (1.15, 0.96, 0.45), m_moss_b, 24),
        ((0.14, 0.16, 0.30), 0.14, (1.10, 1.05, 0.40), m_moss_b, 25),
    ]
    for i, (pos, rad, scl, mat, sd) in enumerate(moss_spots):
        mc.add_sphere(f"MossCap_{i}", rad, pos, mat, scale=scl, segs=14, rings=10, wobble=0.012, seed=sd)

    # Cute tiny sprouting grass leaf pair + gleaming SSR star crystals crowning the floating crag!
    mc.add_sphere("SproutL", 0.055, (-0.36, -0.02, 0.40), m_moss_b, scale=(1.4, 0.55, 0.35), rot=(0, -35, 10), segs=10, rings=6)
    mc.add_sphere("SproutR", 0.050, (0.36, 0.04, 0.39), m_moss_b, scale=(1.3, 0.52, 0.35), rot=(0, 32, -15), segs=10, rings=6)
    mc.add_ico("GoldFleck", 0.065, (-0.12, -0.26, 0.17), m_gold, scale=(1.1, 0.8, 0.8), subdiv=1, wobble=0.008, seed=9)
    # 3 prismatic star-crystals on the floating sky island rim (true SSR 浮空星石!)
    for ci, (cx, cy, cz, cr, ch, crot, cmat) in enumerate([
        (-0.24, 0.14, 0.34, 0.068, 0.30, (-10, -18, 12), m_star_crys),
        (0.26, 0.12, 0.35, 0.056, 0.24, (-12, 20, -15), m_star_gold),
        (-0.14, 0.20, 0.33, 0.044, 0.19, (-18, -8, 28), m_star_crys),
    ]):
        c_prof = [(cr * 0.9, 0.0), (cr, ch * 0.18), (cr * 0.82, ch * 0.72), (0.006, ch)]
        co = mc.add_lathe(f"Emissive_StarCrys_{ci}", c_prof, (cx, cy, cz), cmat, segs=6, cap_bottom=True, cap_top=True)
        mc.set_smooth(co, False)
        co.rotation_euler = Euler([math.radians(a) for a in crot], "XYZ")
        bpy.context.view_layer.objects.active = co
        co.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        co.select_set(False)

    # 3 sparkling blue droplets dangling beneath the floating stone
    drop_prof = [(0.003, 0.0), (0.024, 0.012), (0.030, 0.035), (0.014, 0.082), (0.003, 0.10)]
    for di, (dx, dy, dz) in enumerate([(-0.24, -0.08, -0.08), (0.06, -0.04, -0.14), (0.28, -0.05, -0.09)]):
        mc.add_lathe(f"Emissive_Dew_{di}", drop_prof, (dx, dy, dz), m_drop, segs=10)

    return mc.export_glb(
        "sky_island.glb",
        ground_to_zero=True,
        max_radius=0.66,
        max_tris=5600,
        icon_name="icon_sky_island.png",
        icon_cam_dist=1.82,
        icon_pitch=20.0,
        preview_name="p3_sky_island.png",
        preview_pitch=16.0,
    )


def build_forest_lake():
    """Crystal turquoise forest lake tile with sculpted storybook arched wooden footbridge, bank stones & reeds."""
    mc.clean_scene_keep_mcp()
    m_bed = mc.make_mat("LakeBed", "#2D6A7B", roughness=0.86)
    m_water = mc.make_mat("LakeWater", "#56B9D6", roughness=0.05, alpha=0.78, coat=0.75)
    m_foam = mc.make_mat("LakeFoam", "#E8FCFF", roughness=0.14, alpha=0.86)
    m_wood_a = mc.make_mat("BridgeWoodA", "#A87448", roughness=0.82)
    m_wood_b = mc.make_mat("BridgeWoodB", "#8C5B35", roughness=0.85)
    m_stone = mc.make_mat("BankStone", "#9C948A", roughness=0.86)
    m_reed = mc.make_mat("LakeReed", "#5C9A47", roughness=0.78)
    m_cattail = mc.make_mat("Cattail", "#7C4E32", roughness=0.86)

    # Full-hex turquoise lake cap (replaces TileTopCap cleanly at z_top = 0.0!)
    mc.add_hex_prism("LakeBed", 0.95, 0.94, 0.04, -0.10, m_bed, bevel_w=0.015, bevel_segs=1)
    mc.add_hex_prism("LakeVolume", 0.955, 0.952, 0.095, -0.05, m_water, bevel_w=0.025, bevel_segs=2)
    mc.add_torus("LakeRippleA", 0.44, 0.016, (0.0, 0.0, -0.002), m_foam, maj_segs=24, min_segs=6, scale=(1.05, 0.92, 0.22))
    mc.add_torus("LakeRippleB", 0.24, 0.012, (-0.12, -0.18, -0.001), m_foam, maj_segs=18, min_segs=6, scale=(1.0, 0.95, 0.22))

    # Storybook arched wooden footbridge spanning left-to-right across the upper half (y = +0.16) so front center stays open for frog!
    by = 0.18
    span = 1.18
    arch_h = 0.24
    n_planks = 9
    for i in range(n_planks):
        t = (i / (n_planks - 1)) * 2.0 - 1.0  # -1..+1
        px = t * (span * 0.48)
        pz = 0.04 + arch_h * (1.0 - t * t)
        slope = math.degrees(math.atan(-2.0 * arch_h * t / (span * 0.48)))
        mat = m_wood_a if i % 2 == 0 else m_wood_b
        mc.add_box(f"Plank_{i}", (0.115, 0.42, 0.036), (px, by, pz), mat, rot=(0, -slope, 0), bevel_w=0.010, bevel_segs=1)

    # Curved arched twin bridge stringers + twin arched handrails + 8 stout vertical posts
    for side_y in (by - 0.19, by + 0.19):
        stringer_pts = []
        rail_pts = []
        for s in range(9):
            t = (s / 8.0) * 2.0 - 1.0
            px = t * (span * 0.50)
            pz = 0.02 + arch_h * (1.0 - t * t)
            stringer_pts.append((Vector((px, side_y, pz)), 0.024))
            rail_pts.append((Vector((px, side_y, pz + 0.21)), 0.020))
        mc.add_tube(f"Stringer_{side_y:+.2f}", stringer_pts, m_wood_b, segs=8)
        mc.add_tube(f"Handrail_{side_y:+.2f}", rail_pts, m_wood_a, segs=8)

        for pi, t_post in enumerate([-0.94, -0.32, 0.32, 0.94]):
            px = t_post * (span * 0.48)
            pz = 0.02 + arch_h * (1.0 - t_post * t_post)
            mc.add_cyl(f"BridgePost_{side_y:+.2f}_{pi}", 0.026, 0.024, 0.25, (px, side_y, pz + 0.11), m_wood_b, segs=8, bevel_w=0.006, bevel_segs=1)

    # Cozy mossy bank stones & cattail reeds anchoring bridge abutments
    for si, (sx, sy, sr) in enumerate([(-0.66, by - 0.16, 0.11), (0.66, by - 0.12, 0.10), (-0.64, by + 0.20, 0.09), (0.64, by + 0.22, 0.11)]):
        mc.add_sphere(f"BankStone_{si}", sr, (sx, sy, 0.025), m_stone, scale=(1.2, 1.0, 0.65), segs=12, rings=8, wobble=0.012, seed=40 + si)

    for ri, (rx, ry, rh) in enumerate([(0.58, -0.32, 0.36), (0.65, -0.26, 0.28), (-0.62, -0.28, 0.32)]):
        mc.add_tube(f"Reed_{ri}", [(Vector((rx, ry, -0.02)), 0.014), (Vector((rx + 0.02, ry - 0.02, rh)), 0.008)], m_reed, segs=7)
        if ri != 1:
            mc.add_cyl(f"Cattail_{ri}", 0.022, 0.020, 0.09, (rx + 0.018, ry - 0.018, rh - 0.05), m_cattail, segs=8, bevel_w=0.008, bevel_segs=1)

    return mc.export_glb(
        "forest_lake.glb",
        ground_to_zero=False,
        max_radius=0.96,
        max_tris=6400,
        ao_ground_z=-0.12,
        preview_name="p3_forest_lake.png",
        preview_yaw=20.0,
        preview_pitch=28.0,
    )


def build_underground_spring():
    """Magical luminous cyan subterranean geyser pool with vertical glowing spout, concentric ripples, river stones & cave flowers!"""
    mc.clean_scene_keep_mcp()
    m_pool = mc.make_mat("SpringPool", "#20AEDB", roughness=0.10, emission_hex="#1DB6E8", emission_strength=0.95)
    m_glow_core = mc.make_mat("SpringCore", "#6CE4FC", roughness=0.08, emission_hex="#56DCFA", emission_strength=1.25)
    m_spout = mc.make_mat("SpringSpout", "#38C8F2", roughness=0.08, alpha=0.88, emission_hex="#2EC4F2", emission_strength=1.05)
    m_stone_a = mc.make_mat("CaveStoneA", "#8B8178", roughness=0.84)
    m_stone_b = mc.make_mat("CaveStoneB", "#6D655E", roughness=0.86)
    m_leaf = mc.make_mat("CaveLeaf", "#5FA84E", roughness=0.78)
    m_flw = mc.make_mat("CaveFlower", "#FF9BB8", roughness=0.55, emission_hex="#FF9BB8", emission_strength=0.45)

    # 1. Glowing cyan subterranean pool disc + concentric luminous aqua ripple rings!
    mc.add_cyl("Emissive_PoolBase", 0.62, 0.60, 0.08, (0.0, 0.0, 0.04), m_pool, segs=28, bevel_w=0.025, bevel_segs=2)
    mc.add_torus("Emissive_Ripple1", 0.24, 0.024, (0.0, 0.0, 0.085), m_glow_core, maj_segs=24, min_segs=8, scale=(1.0, 1.0, 0.45))
    mc.add_torus("Emissive_Ripple2", 0.42, 0.018, (0.0, 0.0, 0.082), m_glow_core, maj_segs=28, min_segs=8, scale=(1.0, 1.0, 0.40))

    # 2. Iconic vertical glowing cyan spring waterfall / geyser spout plunging into the center!
    spout_prof = [
        (0.24, 0.08),
        (0.16, 0.16),
        (0.11, 0.34),
        (0.095, 0.56),
        (0.115, 0.78),
        (0.145, 0.94),
    ]
    mc.add_lathe("Emissive_SpoutColumn", spout_prof, (0.0, 0.02, 0.0), m_spout, segs=18, lobe_count=6, lobe_amp=0.08)

    # Frothy luminous splash pearls around spout base
    for i in range(8):
        a = (i / 8.0) * math.tau
        mc.add_sphere(f"Emissive_Splash_{i}", 0.068, (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.11), m_glow_core, scale=(1.1, 1.0, 0.72), segs=10, rings=7)

    # 3. Ring of 14 smooth rounded multi-tone river pebbles framing the glowing spring
    rng = random.Random(303)
    for i in range(14):
        a = (i / 14.0) * math.tau + rng.uniform(-0.08, 0.08)
        r = 0.62 + rng.uniform(-0.03, 0.04)
        mat = m_stone_a if i % 2 == 0 else m_stone_b
        mc.add_sphere(
            f"RiverPebble_{i}",
            rng.uniform(0.088, 0.125),
            (math.cos(a) * r, math.sin(a) * r, 0.065),
            mat,
            scale=(rng.uniform(1.05, 1.35), rng.uniform(0.85, 1.1), rng.uniform(0.55, 0.75)),
            rot=(0, 0, math.degrees(a)),
            segs=12,
            rings=8,
            wobble=0.010,
            seed=300 + i,
        )

    # Tiny glowing pink underground cave flower blooming beside the left pebbles!
    fx, fy = -0.52, -0.34
    mc.add_tube("CaveStem", [(Vector((fx, fy, 0.06)), 0.016), (Vector((fx - 0.02, fy - 0.02, 0.28)), 0.012)], m_leaf, segs=7)
    mc.add_sphere("CaveLeafL", 0.055, (fx - 0.06, fy, 0.14), m_leaf, scale=(1.35, 0.65, 0.30), rot=(0, -28, 15), segs=8, rings=6)
    mc.add_sphere("CaveLeafR", 0.050, (fx + 0.04, fy - 0.02, 0.13), m_leaf, scale=(1.30, 0.62, 0.30), rot=(0, 24, -22), segs=8, rings=6)
    for p in range(5):
        a = (p / 5.0) * math.tau
        mc.add_sphere(f"Emissive_CavePetal_{p}", 0.042, (fx - 0.02 + math.cos(a) * 0.048, fy - 0.02 + math.sin(a) * 0.048, 0.29), m_flw, scale=(1.2, 0.9, 0.5), segs=8, rings=6)
    mc.add_sphere("Emissive_CaveFlwCore", 0.032, (fx - 0.02, fy - 0.02, 0.30), m_glow_core, segs=8, rings=6)

    return mc.export_glb(
        "underground_spring.glb",
        ground_to_zero=True,
        max_radius=0.80,
        max_tris=6400,
        icon_name="icon_underground_spring.png",
        icon_cam_dist=1.82,
        icon_pitch=24.0,
        preview_name="p3_underground_spring.png",
        preview_pitch=18.0,
    )


def build_glow_crystal():
    """Faceted prismatic amethyst crystal cluster on a mossy stone cushion."""
    mc.clean_scene_keep_mcp()
    m_base = mc.make_mat("CrystalRock", "#73647E", roughness=0.86)
    m_moss = mc.make_mat("CrystalMoss", "#6BA44B", roughness=0.82)
    m_crys_a = mc.make_mat("CrystalViolet", "#8E44D8", roughness=0.18, coat=0.80, emission_hex="#8840D4", emission_strength=0.85)
    m_crys_b = mc.make_mat("CrystalLilac", "#B86AF0", roughness=0.14, coat=0.85, emission_hex="#B462EE", emission_strength=1.00)

    mc.add_ico("GeodeBase", 0.38, (0.0, 0.0, 0.12), m_base, scale=(1.22, 1.12, 0.48), subdiv=2, wobble=0.022, seed=41)
    for mi, (mx, my, mr) in enumerate([(-0.28, -0.14, 0.11), (0.28, -0.10, 0.10), (0.04, 0.28, 0.11)]):
        mc.add_sphere(f"CrysMoss_{mi}", mr, (mx, my, 0.12), m_moss, scale=(1.2, 1.0, 0.55), segs=12, rings=8)

    def add_crystal_spire(name, loc, r, h, rot, mat):
        prof = [
            (r * 0.92, 0.0),
            (r, h * 0.12),
            (r * 0.86, h * 0.74),
            (0.008, h),
        ]
        obj = mc.add_lathe(name, prof, loc, mat, segs=6, cap_bottom=True, cap_top=True)
        mc.set_smooth(obj, False)  # Crisp faceted jewel faces!
        obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        obj.select_set(False)
        return obj

    spires = [
        ((0.0, 0.0, 0.14), 0.145, 0.84, (4, -3, 12), m_crys_b),
        ((-0.18, -0.06, 0.12), 0.115, 0.62, (12, -22, 30), m_crys_a),
        ((0.18, -0.08, 0.12), 0.110, 0.58, (14, 24, -18), m_crys_a),
        ((-0.08, 0.16, 0.12), 0.105, 0.54, (-18, -14, 48), m_crys_b),
        ((0.14, 0.14, 0.12), 0.095, 0.46, (-16, 20, -40), m_crys_a),
        ((-0.26, 0.08, 0.10), 0.075, 0.34, (-10, -34, 15), m_crys_b),
        ((0.04, -0.22, 0.10), 0.082, 0.38, (28, 6, 8), m_crys_b),
    ]
    for si, (loc, r, h, rot, mat) in enumerate(spires):
        add_crystal_spire(f"Emissive_Spire_{si}", loc, r, h, rot, mat)

    return mc.export_glb(
        "glow_crystal.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=3800,
        icon_name="icon_glow_crystal.png",
        icon_cam_dist=1.82,
        icon_pitch=18.0,
        preview_name="p3_glow_crystal.png",
        preview_pitch=15.0,
    )


def build_root_burrow():
    """Cozy arched earth cave framed by twisting gnarled roots and warm glowing lantern orbs."""
    mc.clean_scene_keep_mcp()
    m_earth = mc.make_mat("BurrowEarth", "#7D5236", roughness=0.90)
    m_dark = mc.make_mat("BurrowHole", "#4F2E1A", roughness=0.94)
    m_warm_in = mc.make_mat("BurrowWarmGlow", "#FFB84D", roughness=0.20, emission_hex="#FFAA36", emission_strength=1.45)
    m_root = mc.make_mat("BurrowRoot", "#9B6A44", roughness=0.86)
    m_pebble = mc.make_mat("BurrowPebble", "#9E9388", roughness=0.84)
    m_moss = mc.make_mat("BurrowMoss", "#6BA652", roughness=0.84)
    m_glow = mc.make_mat("BurrowOrb", "#FFD966", roughness=0.16, emission_hex="#FFCC44", emission_strength=1.8)

    # Cozy earth hill mound with warm glowing interior hobbit doorway & mossy cap
    mc.add_sphere("EarthDome", 0.48, (0.0, 0.10, 0.24), m_earth, scale=(1.22, 0.96, 0.88), segs=20, rings=14, wobble=0.02, seed=55)
    mc.add_sphere("BurrowMossTop", 0.30, (0.0, 0.14, 0.56), m_moss, scale=(1.28, 1.05, 0.34), segs=14, rings=9, wobble=0.015, seed=56)
    mc.add_sphere("TunnelDark", 0.26, (0.0, -0.22, 0.22), m_dark, scale=(1.02, 0.65, 1.02), segs=16, rings=10)
    mc.add_sphere("Emissive_WarmWindow", 0.14, (0.0, -0.27, 0.22), m_warm_in, scale=(1.05, 0.45, 0.92), segs=12, rings=8)

    # 3 twisting gnarled root arches hugging the cave entrance
    for ri, (s_off, r_arc, rad) in enumerate([(0.0, 0.34, 0.055), (-0.06, 0.38, 0.044), (0.05, 0.41, 0.038)]):
        pts = []
        for k in range(9):
            a = math.radians(-10 + (k / 8.0) * 200)
            px = math.cos(a) * r_arc
            py = -0.24 + s_off + math.sin(a * 2.0) * 0.03
            pz = 0.05 + max(0.0, math.sin(a)) * (r_arc * 1.15)
            pts.append((Vector((px, py, pz)), rad * (1.0 - 0.18 * abs(k - 4) / 4.0)))
        mc.add_tube(f"RootArch_{ri}", pts, m_root, segs=9)

    # Smooth pebbles & 2 warm glowing wall orbs flanking the cave arch
    for pi, (px, py, pz, pr) in enumerate([(-0.42, -0.22, 0.07, 0.09), (0.42, -0.20, 0.07, 0.095), (-0.34, -0.30, 0.05, 0.07), (0.35, -0.29, 0.05, 0.075)]):
        mc.add_sphere(f"Pebble_{pi}", pr, (px, py, pz), m_pebble, scale=(1.2, 1.0, 0.7), segs=10, rings=7)
    mc.add_sphere("Emissive_OrbL", 0.052, (-0.32, -0.28, 0.32), m_glow, segs=10, rings=8)
    mc.add_sphere("Emissive_OrbR", 0.052, (0.32, -0.28, 0.32), m_glow, segs=10, rings=8)

    return mc.export_glb(
        "root_burrow.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=5200,
        icon_name="icon_root_burrow.png",
        icon_cam_dist=1.82,
        icon_pitch=18.0,
        preview_name="p3_root_burrow.png",
        preview_pitch=14.0,
    )


def build_flower_asset(filename, petal_hex, center_hex, icon_name=None, preview_name=None, rose=False, emissive=False):
    mc.clean_scene_keep_mcp()
    m_stem = mc.make_mat("FlwStem", "#589A46", roughness=0.78)
    m_leaf = mc.make_mat("FlwLeaf", "#6CB052", roughness=0.76)
    m_moss = mc.make_mat("FlwMoss", "#72AA4E", roughness=0.84)
    m_center = mc.make_mat("FlwCenter", center_hex, roughness=0.55, emission_hex=center_hex if emissive else None, emission_strength=1.15 if emissive else 0.0)
    m_petal = mc.make_mat("FlwPetal", petal_hex, roughness=0.52 if not emissive else 0.34, emission_hex=petal_hex if emissive else None, emission_strength=0.75 if emissive else 0.0)
    m_petal_outer = mc.make_mat("FlwPetalOuter", "#9450D4", roughness=0.45) if (rose and emissive) else m_petal

    # Soft leafy moss cushion base
    mc.add_sphere("BaseMoss", 0.28, (0.0, 0.0, 0.045), m_moss, scale=(1.32, 1.25, 0.32), segs=14, rings=9)

    spots = [
        (0.0, 0.0, 0.44, 1.18, (0.02, -0.04)),
        (-0.32, -0.20, 0.32, 0.96, (-0.06, -0.05)),
        (0.30, -0.18, 0.35, 1.00, (0.05, -0.05)),
        (-0.22, 0.28, 0.30, 0.90, (-0.04, 0.04)),
        (0.24, 0.26, 0.34, 0.94, (0.04, 0.04)),
    ][: (3 if rose else 5)]

    prefix = "Emissive_" if emissive else ""
    for i, (fx, fy, fh, sc, (lx, ly)) in enumerate(spots):
        # Gently curved stem!
        stem_pts = [
            (Vector((fx * 0.72, fy * 0.72, 0.03)), 0.030 * sc),
            (Vector((fx * 0.92 + lx * 0.5, fy * 0.92 + ly * 0.5, fh * 0.52)), 0.024 * sc),
            (Vector((fx + lx, fy + ly, fh)), 0.020 * sc),
        ]
        mc.add_tube(f"Stem_{i}", stem_pts, m_stem, segs=8)
        # Paired cupped clay leaves
        mc.add_sphere(f"LeafL_{i}", 0.095 * sc, (fx - 0.10 * sc, fy, fh * 0.36), m_leaf, scale=(1.42, 0.68, 0.32), rot=(0, -28, 22), segs=10, rings=7)
        mc.add_sphere(f"LeafR_{i}", 0.088 * sc, (fx + 0.10 * sc, fy + 0.03, fh * 0.32), m_leaf, scale=(1.32, 0.65, 0.32), rot=(0, 26, -28), segs=10, rings=7)

        hx, hy, hz = fx + lx, fy + ly, fh
        if rose:
            mc.add_sphere(f"{prefix}Core_{i}", 0.072 * sc, (hx, hy, hz + 0.04), m_center, segs=10, rings=7)
            for p in range(6):
                a = (p / 6.0) * math.tau + i * 0.5
                mc.add_sphere(f"{prefix}R1_{i}_{p}", 0.072 * sc, (hx + math.cos(a) * 0.082 * sc, hy + math.sin(a) * 0.082 * sc, hz + 0.035), m_petal, scale=(1.12, 0.72, 1.15), rot=(22, 0, math.degrees(a) + 90), segs=10, rings=6)
            for p in range(7):
                a = (p / 7.0) * math.tau + 0.35 + i * 0.4
                mc.add_sphere(f"R2_{i}_{p}", 0.088 * sc, (hx + math.cos(a) * 0.145 * sc, hy + math.sin(a) * 0.145 * sc, hz + 0.005), m_petal_outer, scale=(1.16, 0.68, 0.95), rot=(42, 0, math.degrees(a) + 90), segs=10, rings=6)
        else:
            mc.add_sphere(f"{prefix}Center_{i}", 0.070 * sc, (hx, hy, hz + 0.025), m_center, scale=(1.0, 1.0, 0.72), segs=12, rings=8)
            for p in range(5):
                a = (p / 5.0) * math.tau + i * 0.45
                mc.add_sphere(
                    f"{prefix}Petal_{i}_{p}",
                    0.078 * sc,
                    (hx + math.cos(a) * 0.112 * sc, hy + math.sin(a) * 0.112 * sc, hz + 0.005),
                    m_petal,
                    scale=(1.28, 1.06, 0.48),
                    rot=(0, -16, math.degrees(a)),
                    segs=10,
                    rings=7,
                )

    if emissive:
        m_star = mc.make_mat("StarDust", "#FFF7B8", roughness=0.14, emission_hex="#FFF299", emission_strength=2.2)
        for si, (sx, sy, sz) in enumerate([(-0.24, 0.08, 0.66), (0.26, -0.12, 0.74), (0.04, 0.22, 0.84)]):
            mc.add_sphere(f"Emissive_Star_{si}", 0.036, (sx, sy, sz), m_star, segs=8, rings=6)

    return mc.export_glb(
        filename,
        ground_to_zero=True,
        max_radius=0.78,
        max_tris=6800,
        icon_name=icon_name,
        icon_cam_dist=1.76,
        icon_pitch=26.0,
        preview_name=preview_name,
        preview_pitch=24.0,
    )


def run_batch3():
    res = []
    res.append(build_floating_cloud())
    res.append(build_mini_balloon())
    res.append(build_sky_island())
    res.append(build_forest_lake())
    res.append(build_underground_spring())
    res.append(build_glow_crystal())
    res.append(build_root_burrow())
    res.append(build_flower_asset("flower_red.glb", "#E95E50", "#FFDB66", icon_name="icon_flower_red.png", preview_name="p3_flower_red.png"))
    res.append(build_flower_asset("flower_pink.glb", "#F8A2C6", "#FFE78C"))
    res.append(build_flower_asset("flower_white.glb", "#FCF8EC", "#F6C84C", icon_name="icon_flower_white.png"))
    res.append(build_flower_asset("star_rose.glb", "#C27AF0", "#FFD452", rose=True, emissive=True))
    mc.clean_scene_keep_mcp()
    return res

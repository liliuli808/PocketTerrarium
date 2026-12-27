"""
Pocket Terrarium — v2.0 & v3.0 Cozy Clay 3D Assets & Studio Icons (Blender 4.2)
Generates:
  - v2 items (10 GLBs): flower_red, flower_white, flower_pink, star_rose,
    forest_lake, spirit_treehouse, sakura_tree, capybara, snack_fish, snack_berry
  - v3 vertical items (8 GLBs): underground_spring, glow_crystal, root_burrow, mole,
    floating_cloud, mini_balloon, sky_island, star_owl
  - 11 crisp Cycles transparent 3D UI icons in assets/icons/
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Euler

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import generate_clay_assets as base

OUT_MODEL_DIR = base.OUT_MODEL_DIR
OUT_ICON_DIR = base.OUT_ICON_DIR


def build_flower_cluster(petal_hex, center_hex, stem_hex="#5E9C4E", leaf_hex="#6EAF56", count=5, emissive_petal=False, rose=False):
    m_stem = base.make_mat("FlwStem", stem_hex, roughness=0.80)
    m_leaf = base.make_mat("FlwLeaf", leaf_hex, roughness=0.78)
    m_center = base.make_mat("FlwCenter", center_hex, roughness=0.62, emission_hex=center_hex if emissive_petal else None, emission_strength=1.5 if emissive_petal else 0.0)
    m_petal = base.make_mat(
        "FlwPetal",
        petal_hex,
        roughness=0.58 if not emissive_petal else 0.25,
        emission_hex=petal_hex if emissive_petal else None,
        emission_strength=1.35 if emissive_petal else 0.0,
    )

    positions = [
        (0.0, 0.0, 0.42, 1.15),
        (-0.34, -0.22, 0.30, 0.90),
        (0.32, -0.20, 0.33, 0.95),
        (-0.24, 0.30, 0.28, 0.86),
        (0.26, 0.28, 0.32, 0.92),
    ][:count]

    for i, (fx, fy, fh, sc) in enumerate(positions):
        base.add_beveled_cyl(f"Stem_{i}", 0.032 * sc, 0.024 * sc, fh, (fx, fy, fh * 0.5), m_stem, verts=6, bevel_w=0.005, bevel_segs=1)
        # Paired clay leaves
        base.add_uv_sphere(f"LeafL_{i}", 0.095 * sc, (fx - 0.11 * sc, fy, fh * 0.36), m_leaf, scale=(1.35, 0.62, 0.35), rot=(0, -28, 22), segs=8, rings=5)
        base.add_uv_sphere(f"LeafR_{i}", 0.085 * sc, (fx + 0.10 * sc, fy + 0.04, fh * 0.32), m_leaf, scale=(1.25, 0.58, 0.35), rot=(0, 26, -32), segs=8, rings=5)

        head_prefix = "Emissive_" if emissive_petal else ""
        if rose:
            # Layered sculpted rose bloom
            base.add_uv_sphere(f"{head_prefix}RoseCore_{i}", 0.078 * sc, (fx, fy, fh + 0.04), m_center, scale=(1.0, 1.0, 0.85), segs=8, rings=5)
            for p in range(6):
                a = (p / 6.0) * math.tau + i * 0.5
                base.add_uv_sphere(
                    f"{head_prefix}RoseP1_{i}_{p}",
                    0.075 * sc,
                    (fx + math.cos(a) * 0.085 * sc, fy + math.sin(a) * 0.085 * sc, fh + 0.035),
                    m_petal,
                    scale=(1.1, 0.72, 1.15),
                    rot=(18, 0, math.degrees(a) + 90),
                    segs=7,
                    rings=4,
                )
            for p in range(7):
                a = (p / 7.0) * math.tau + 0.35 + i * 0.4
                base.add_uv_sphere(
                    f"{head_prefix}RoseP2_{i}_{p}",
                    0.090 * sc,
                    (fx + math.cos(a) * 0.145 * sc, fy + math.sin(a) * 0.145 * sc, fh + 0.005),
                    m_petal,
                    scale=(1.15, 0.65, 0.95),
                    rot=(38, 0, math.degrees(a) + 90),
                    segs=7,
                    rings=4,
                )
        else:
            base.add_uv_sphere(f"{head_prefix}Center_{i}", 0.068 * sc, (fx, fy, fh + 0.02), m_center, scale=(1.0, 1.0, 0.75), segs=8, rings=5)
            for p in range(5):
                a = (p / 5.0) * math.tau + i * 0.45
                base.add_uv_sphere(
                    f"{head_prefix}Petal_{i}_{p}",
                    0.075 * sc,
                    (fx + math.cos(a) * 0.105 * sc, fy + math.sin(a) * 0.105 * sc, fh),
                    m_petal,
                    scale=(1.22, 1.05, 0.50),
                    rot=(0, -14, math.degrees(a)),
                    segs=7,
                    rings=4,
                )


def build_flower_red():
    base.clear_scene()
    build_flower_cluster("#E0664F", "#FFD966", count=5)
    base.normalize_and_export("flower_red.glb", ground_to_zero=True, max_radius=0.78, icon_name="icon_flower_red.png", icon_cam_dist=1.75, icon_pitch=26.0)


def build_flower_white():
    base.clear_scene()
    build_flower_cluster("#F7F4E6", "#F2C14E", count=5)
    base.normalize_and_export("flower_white.glb", ground_to_zero=True, max_radius=0.78, icon_name="icon_flower_white.png", icon_cam_dist=1.75, icon_pitch=26.0)


def build_flower_pink():
    base.clear_scene()
    build_flower_cluster("#F2A6CB", "#FFE68A", count=5)
    base.normalize_and_export("flower_pink.glb", ground_to_zero=True, max_radius=0.80)


def build_star_rose():
    base.clear_scene()
    build_flower_cluster("#D3A6F2", "#FFF6B8", stem_hex="#467A6E", leaf_hex="#5A9682", count=3, emissive_petal=True, rose=True)
    # Floating tiny stardust orbs
    m_star = base.make_mat("StarDust", "#FFF7B8", roughness=0.18, emission_hex="#FFF299", emission_strength=2.2)
    for i, (sx, sy, sz) in enumerate([(-0.26, 0.10, 0.68), (0.28, -0.14, 0.76), (0.04, 0.24, 0.88), (-0.08, -0.26, 0.64)]):
        base.add_uv_sphere(f"Emissive_Star_{i}", 0.038, (sx, sy, sz), m_star, segs=6, rings=4)
    base.normalize_and_export("star_rose.glb", ground_to_zero=True, max_radius=0.80)


def build_forest_lake():
    base.clear_scene()
    m_bed = base.make_mat("LakeBed", "#2D6373", roughness=0.86)
    m_water = base.make_mat("LakeWater", "#4CA6C8", roughness=0.05, alpha=0.78)
    m_foam = base.make_mat("LakeFoam", "#E0FAFF", roughness=0.14, alpha=0.82)
    m_wood = base.make_mat("BridgeWood", "#9C6B43", roughness=0.82)
    m_rail = base.make_mat("BridgeRail", "#7A4F2E", roughness=0.84)
    m_pad = base.make_mat("LakePad", "#5FA148", roughness=0.78)
    m_lotus = base.make_mat("LakeLotus", "#F5A8BF", roughness=0.68)

    # Full-hex lake cap (replaces TileTopCap)
    base.add_hex_prism("LakeBed", r_bot=0.95, r_top=0.94, height=0.04, z_center=-0.10, mat=m_bed, bevel_w=0.015, bevel_segs=1)
    base.add_hex_prism("LakeVolume", r_bot=0.955, r_top=0.952, height=0.095, z_center=-0.05, mat=m_water, bevel_w=0.025, bevel_segs=2)
    base.add_torus("LakeRipple", 0.42, 0.016, (0.0, 0.0, -0.002), m_foam, maj_segs=18, min_segs=5, scale=(1.0, 0.92, 0.22))

    # Arched wooden footbridge spanning center of the lake!
    n_planks = 9
    for i in range(n_planks):
        t = (i / (n_planks - 1)) - 0.5
        px = t * 1.18
        pz = 0.06 + math.cos(t * math.pi) * 0.30
        pitch = math.degrees(math.atan2(-math.sin(t * math.pi) * math.pi * 0.30, 1.18))
        base.add_beveled_box(f"Plank_{i}", (0.145, 0.46, 0.045), (px, 0.0, pz), m_wood, bevel_w=0.01, bevel_segs=1, rot=(0, -pitch, 0))
    # Bridge railing posts & curved side handrails
    for side in (-0.21, 0.21):
        for t in (-0.48, -0.16, 0.16, 0.48):
            px = t * 1.18
            pz = 0.06 + math.cos(t * math.pi) * 0.30 + 0.16
            base.add_beveled_cyl(f"BPost_{side}_{t}", 0.024, 0.022, 0.32, (px, side, pz), m_rail, verts=6, bevel_w=0.004, bevel_segs=1)
        for seg_i in range(4):
            t0 = -0.48 + seg_i * 0.24
            t1 = t0 + 0.24
            p0 = Vector((t0 * 1.18, side, 0.36 + math.cos(t0 * math.pi) * 0.30))
            p1 = Vector((t1 * 1.18, side, 0.36 + math.cos(t1 * math.pi) * 0.30))
            mid = (p0 + p1) * 0.5
            diff = p1 - p0
            pitch = -math.degrees(math.atan2(diff.z, diff.x))
            base.add_beveled_box(f"BRail_{side}_{seg_i}", (diff.length + 0.04, 0.036, 0.036), tuple(mid), m_rail, bevel_w=0.008, bevel_segs=1, rot=(0, pitch, 0))

    # Lotus leaf & pink lotus blossom
    base.add_beveled_cyl("LotusPad", 0.18, 0.18, 0.022, (-0.34, -0.46, 0.005), m_pad, verts=12, bevel_w=0.005, bevel_segs=1)
    base.add_uv_sphere("LotusBloom", 0.072, (-0.34, -0.46, 0.05), m_lotus, scale=(1.1, 1.1, 0.72), segs=8, rings=5)

    base.normalize_and_export("forest_lake.glb", ground_to_zero=False, max_radius=0.965, ao_ground_z=-0.12)


def build_spirit_treehouse():
    base.clear_scene()
    m_trunk = base.make_mat("THTrunk", "#5C3A26", roughness=0.88)
    m_bark_l = base.make_mat("THDeck", "#9C6D46", roughness=0.84)
    m_roof = base.make_mat("THRoof", "#4D826D", roughness=0.76)
    m_leaf1 = base.make_mat("THLeaf1", "#3D7047", roughness=0.80)
    m_leaf2 = base.make_mat("THLeaf2", "#528B56", roughness=0.78)
    m_leaf3 = base.make_mat("THLeaf3", "#6DA86B", roughness=0.76)
    m_glow = base.make_mat("THGlow", "#FFE580", roughness=0.22, emission_hex="#FFD25A", emission_strength=1.55)
    m_lantern = base.make_mat("THLantern", "#FFF09E", roughness=0.18, emission_hex="#FFE27A", emission_strength=1.8)

    # Thick gnarled ancient trunk + roots
    base.add_beveled_cyl("THTrunk", 0.36, 0.24, 0.92, (0, 0, 0.46), m_trunk, verts=10, bevel_w=0.04, bevel_segs=2)
    for i in range(4):
        a = i * 90.0 + 35.0
        ar = math.radians(a)
        base.add_beveled_cyl(f"Root_{i}", 0.14, 0.08, 0.46, (math.cos(ar) * 0.28, math.sin(ar) * 0.28, 0.14), m_trunk, verts=7, bevel_w=0.02, bevel_segs=1, rot=(48, 0, a - 90))

    # Elevated wooden deck + miniature treehouse cabin
    base.add_beveled_cyl("Deck", 0.56, 0.52, 0.09, (0, 0, 0.86), m_bark_l, verts=8, bevel_w=0.025, bevel_segs=1)
    base.add_beveled_box("HouseBody", (0.56, 0.50, 0.44), (0, 0, 1.12), m_bark_l, bevel_w=0.04, bevel_segs=2)
    base.add_beveled_cyl("Emissive_THWinF", 0.10, 0.10, 0.06, (0.0, -0.25, 1.14), m_glow, verts=10, bevel_w=0.01, bevel_segs=1, rot=(90, 0, 0))
    base.add_beveled_cyl("Emissive_THWinS", 0.09, 0.09, 0.06, (0.28, 0.0, 1.14), m_glow, verts=10, bevel_w=0.01, bevel_segs=1, rot=(0, 90, 0))
    # Whimsical mossy peaked roof
    roof_prof = [(0.52, 1.32), (0.44, 1.44), (0.24, 1.64), (0.06, 1.78), (0.01, 1.84)]
    base.add_lathe("THRoofCone", roof_prof, (0, 0, 0), m_roof, segs=10)

    # Lush rounded canopy puffs framing the treehouse
    puffs = [
        (-0.42, 0.22, 1.24, 0.34, m_leaf1),
        (0.42, 0.26, 1.28, 0.32, m_leaf2),
        (0.0, 0.42, 1.44, 0.36, m_leaf1),
        (-0.34, -0.18, 1.50, 0.26, m_leaf3),
        (0.32, -0.16, 1.58, 0.24, m_leaf3),
    ]
    for i, (px, py, pz, pr, mat) in enumerate(puffs):
        base.add_ico_clay(f"THCanopy_{i}", pr, (px, py, pz), mat, scale=(1.1, 1.0, 0.85), subdiv=1, wobble=0.02, seed=100 + i)

    # Hanging glowing fairy lanterns
    for i, (lx, ly, lz) in enumerate([(-0.46, -0.26, 0.72), (0.46, -0.24, 0.74)]):
        base.add_uv_sphere(f"Emissive_FairyLamp_{i}", 0.065, (lx, ly, lz), m_lantern, scale=(0.9, 0.9, 1.25), segs=8, rings=5)

    # Rope ladder at front
    base.add_beveled_box("LadderL", (0.032, 0.032, 0.76), (-0.12, -0.46, 0.44), m_bark_l, bevel_w=0.005, bevel_segs=1, rot=(-16, 0, 0))
    base.add_beveled_box("LadderR", (0.032, 0.032, 0.76), (0.12, -0.46, 0.44), m_bark_l, bevel_w=0.005, bevel_segs=1, rot=(-16, 0, 0))
    for r_i in range(4):
        rz = 0.16 + r_i * 0.18
        ry = -0.54 + r_i * 0.048
        base.add_beveled_box(f"Rung_{r_i}", (0.26, 0.028, 0.028), (0.0, ry, rz), m_bark_l, bevel_w=0.005, bevel_segs=1)

    base.normalize_and_export("spirit_treehouse.glb", ground_to_zero=True, max_radius=0.86)


def build_sakura_tree():
    base.clear_scene()
    m_trunk = base.make_mat("SakuraTrunk", "#6B4A3E", roughness=0.86)
    m_blossom1 = base.make_mat("SakuraDeep", "#F097AD", roughness=0.78)
    m_blossom2 = base.make_mat("SakuraMid", "#FFAEC2", roughness=0.76)
    m_blossom3 = base.make_mat("SakuraLight", "#FFD4DF", roughness=0.74)

    base.add_beveled_cyl("SakuraTrunk", 0.16, 0.10, 0.76, (0.0, 0.0, 0.36), m_trunk, verts=9, bevel_w=0.025, bevel_segs=1, rot=(6, 8, 0))
    base.add_beveled_cyl("SakuraBranch1", 0.08, 0.05, 0.42, (0.20, -0.06, 0.72), m_trunk, verts=7, bevel_w=0.015, bevel_segs=1, rot=(8, 42, -10))
    base.add_beveled_cyl("SakuraBranch2", 0.075, 0.045, 0.40, (-0.18, 0.08, 0.76), m_trunk, verts=7, bevel_w=0.015, bevel_segs=1, rot=(-10, -40, 12))

    # Billowing cloud-like pink sakura canopy
    clouds = [
        (0.0, 0.0, 1.08, 0.42, m_blossom2, (1.18, 1.05, 0.72)),
        (0.34, -0.10, 0.96, 0.32, m_blossom1, (1.12, 1.0, 0.74)),
        (-0.32, 0.10, 1.00, 0.33, m_blossom1, (1.10, 1.0, 0.72)),
        (0.06, 0.24, 1.24, 0.28, m_blossom3, (1.14, 0.98, 0.70)),
        (-0.14, -0.22, 1.18, 0.26, m_blossom3, (1.08, 1.0, 0.72)),
    ]
    for i, (cx, cy, cz, cr, mat, sc) in enumerate(clouds):
        base.add_ico_clay(f"SakuraCloud_{i}", cr, (cx, cy, cz), mat, scale=sc, subdiv=2, wobble=0.022, seed=120 + i)

    # Fallen petals around trunk base
    for i in range(6):
        a = (i / 6.0) * math.tau + 0.2
        base.add_uv_sphere(f"FallenPetal_{i}", 0.048, (math.cos(a) * 0.42, math.sin(a) * 0.40, 0.018), m_blossom3, scale=(1.2, 0.85, 0.28), segs=6, rings=4)

    base.normalize_and_export("sakura_tree.glb", ground_to_zero=True, max_radius=0.84, icon_name="icon_sakura_tree.png", icon_cam_dist=1.80, icon_pitch=18.0)


def build_capybara():
    base.clear_scene()
    m_fur = base.make_mat("CapyFur", "#A6774F", roughness=0.84)
    m_snout = base.make_mat("CapySnout", "#8C603C", roughness=0.86)
    m_dark = base.make_mat("CapyDark", "#2E2119", roughness=0.40)
    m_yuzu = base.make_mat("CapyYuzu", "#F59C2F", roughness=0.52)
    m_leaf = base.make_mat("CapyLeaf", "#5B9E4C", roughness=0.72)

    cx, cy, cz = -0.10, 0.08, 0.04
    base.add_uv_sphere("CapyBody", 0.22, (cx, cy, cz + 0.14), m_fur, scale=(1.05, 1.32, 0.78), segs=12, rings=8)
    hx, hy, hz = cx, cy - 0.22, cz + 0.25
    base.add_uv_sphere("CapyHead", 0.135, (hx, hy, hz), m_fur, scale=(0.95, 1.25, 0.92), segs=12, rings=8)
    base.add_beveled_box("CapySnout", (0.14, 0.15, 0.12), (hx, hy - 0.11, hz - 0.01), m_snout, bevel_w=0.045, bevel_segs=2)
    base.add_uv_sphere("CapyEarL", 0.036, (hx - 0.085, hy + 0.04, hz + 0.10), m_snout, segs=7, rings=5)
    base.add_uv_sphere("CapyEarR", 0.036, (hx + 0.085, hy + 0.04, hz + 0.10), m_snout, segs=7, rings=5)
    # Peaceful squinted eyes & nose
    base.add_beveled_box("CapyEyeL", (0.040, 0.014, 0.012), (hx - 0.068, hy - 0.075, hz + 0.045), m_dark, bevel_w=0.003, bevel_segs=1)
    base.add_beveled_box("CapyEyeR", (0.040, 0.014, 0.012), (hx + 0.068, hy - 0.075, hz + 0.045), m_dark, bevel_w=0.003, bevel_segs=1)
    base.add_uv_sphere("CapyNose", 0.022, (hx, hy - 0.19, hz + 0.018), m_dark, scale=(1.2, 0.65, 0.7), segs=6, rings=4)
    # Iconic yuzu tangerine resting on head!
    base.add_uv_sphere("YuzuOrange", 0.065, (hx, hy + 0.01, hz + 0.165), m_yuzu, scale=(1.05, 1.05, 0.90), segs=10, rings=6)
    base.add_uv_sphere("YuzuLeaf", 0.032, (hx + 0.03, hy, hz + 0.228), m_leaf, scale=(1.3, 0.65, 0.35), rot=(0, -25, 20), segs=6, rings=4)

    base.normalize_and_export("capybara.glb", ground_to_zero=False, max_radius=0.72, ao_ground_z=0.0)


def build_snack_fish():
    base.clear_scene()
    m_fish = base.make_mat("FishBody", "#E8B95B", roughness=0.68)
    m_belly = base.make_mat("FishBelly", "#F8DF9D", roughness=0.72)
    m_eye = base.make_mat("FishEye", "#2E241C", roughness=0.25)

    base.add_uv_sphere("FishMain", 0.24, (0.0, 0.0, 0.16), m_fish, scale=(1.55, 0.72, 0.56), segs=12, rings=8)
    base.add_uv_sphere("FishStripe", 0.18, (0.02, -0.08, 0.14), m_belly, scale=(1.25, 0.55, 0.42), segs=10, rings=6)
    base.add_beveled_cyl("FishTail", 0.16, 0.04, 0.26, (-0.40, 0.0, 0.16), m_fish, verts=6, bevel_w=0.02, bevel_segs=1, rot=(0, -90, 0))
    base.add_uv_sphere("FishFinTop", 0.09, (0.0, 0.0, 0.31), m_fish, scale=(1.35, 0.35, 0.75), segs=8, rings=5)
    base.add_uv_sphere("FishEyeL", 0.034, (0.22, -0.14, 0.20), m_eye, segs=7, rings=4)
    base.add_uv_sphere("FishEyeR", 0.034, (0.22, 0.14, 0.20), m_eye, segs=7, rings=4)

    base.normalize_and_export("snack_fish.glb", ground_to_zero=True, max_radius=0.68, icon_name="icon_snack_fish.png", icon_cam_dist=1.80, icon_yaw=14.0, icon_pitch=24.0)


def build_snack_berry():
    base.clear_scene()
    m_berry = base.make_mat("BerryRed", "#E04352", roughness=0.38)
    m_berry2 = base.make_mat("BerryPink", "#EC6470", roughness=0.40)
    m_leaf = base.make_mat("BerryLeaf", "#5DA352", roughness=0.72)

    base.add_uv_sphere("Berry1", 0.20, (-0.12, -0.06, 0.20), m_berry, segs=11, rings=7)
    base.add_uv_sphere("Berry2", 0.18, (0.18, 0.06, 0.18), m_berry2, segs=11, rings=7)
    base.add_uv_sphere("Berry3", 0.16, (-0.02, 0.18, 0.16), m_berry, segs=10, rings=6)
    base.add_uv_sphere("BLeaf1", 0.12, (-0.06, -0.06, 0.39), m_leaf, scale=(1.3, 0.72, 0.32), rot=(15, -24, 15), segs=8, rings=5)
    base.add_uv_sphere("BLeaf2", 0.11, (0.14, 0.06, 0.36), m_leaf, scale=(1.2, 0.70, 0.32), rot=(-12, 26, -28), segs=8, rings=5)

    base.normalize_and_export("snack_berry.glb", ground_to_zero=True, max_radius=0.62, icon_name="icon_snack_berry.png", icon_cam_dist=1.80, icon_pitch=24.0)


# ============================================================
# v3.0 Vertical Underground Layer (layer = -1)
# ============================================================
def build_underground_spring():
    base.clear_scene()
    m_rock = base.make_mat("SpringRock", "#54636E", roughness=0.80)
    m_water = base.make_mat("SpringGlowWater", "#4EC0FF", roughness=0.14, emission_hex="#3AAEF5", emission_strength=1.45)
    m_foam = base.make_mat("SpringFoam", "#DDF7FF", roughness=0.16, emission_hex="#C8F2FF", emission_strength=1.7)

    base.add_hex_prism("SpringStoneRim", r_bot=0.92, r_top=0.88, height=0.22, z_center=0.11, mat=m_rock, bevel_w=0.05, bevel_segs=2)
    base.add_beveled_cyl("Emissive_SpringPool", 0.68, 0.68, 0.14, (0, 0, 0.21), m_water, verts=16, bevel_w=0.02, bevel_segs=1)
    base.add_torus("Emissive_SpringRing", 0.36, 0.032, (0, 0, 0.29), m_foam, maj_segs=16, min_segs=6, scale=(1, 1, 0.4))
    for i in range(4):
        a = i * (math.tau / 4.0) + 0.4
        base.add_ico_clay(f"SRock_{i}", 0.18, (math.cos(a) * 0.64, math.sin(a) * 0.64, 0.28), m_rock, scale=(1.1, 0.9, 0.72), subdiv=1, wobble=0.015, seed=140 + i)
    base.normalize_and_export("underground_spring.glb", ground_to_zero=True, max_radius=0.95, icon_name="icon_underground_spring.png", icon_cam_dist=1.80, icon_pitch=28.0)


def build_glow_crystal():
    base.clear_scene()
    m_base = base.make_mat("CrystalRock", "#544A5C", roughness=0.82)
    m_c1 = base.make_mat("CrystalPurple", "#C882E0", roughness=0.18, emission_hex="#BC6CE0", emission_strength=1.45)
    m_c2 = base.make_mat("CrystalPink", "#E8A6E8", roughness=0.16, emission_hex="#E296EA", emission_strength=1.7)

    base.add_ico_clay("CBase", 0.48, (0, 0, 0.16), m_base, scale=(1.2, 1.05, 0.45), subdiv=2, wobble=0.02, seed=150)
    spires = [
        ("Main", (0.0, 0.0, 0.56), 0.20, 0.04, 0.92, (4, -6, 15), m_c1),
        ("Left", (-0.26, -0.10, 0.42), 0.14, 0.03, 0.68, (18, -22, 42), m_c2),
        ("Right", (0.28, 0.12, 0.44), 0.15, 0.03, 0.72, (-16, 20, -25), m_c1),
        ("Front", (0.12, -0.26, 0.34), 0.11, 0.025, 0.52, (24, 14, 5), m_c2),
    ]
    for tag, loc, r1, r2, h, rot, mat in spires:
        base.add_beveled_cyl(f"Emissive_Crystal_{tag}", r1, r2, h, loc, mat, verts=6, bevel_w=0.015, bevel_segs=1, rot=rot)
    base.normalize_and_export("glow_crystal.glb", ground_to_zero=True, max_radius=0.80, icon_name="icon_glow_crystal.png", icon_cam_dist=1.80, icon_pitch=22.0)


def build_root_burrow():
    base.clear_scene()
    m_soil = base.make_mat("BurrowSoil", "#7A5236", roughness=0.90)
    m_root = base.make_mat("BurrowRoot", "#5B3B24", roughness=0.88)
    m_hole = base.make_mat("BurrowHole", "#2D1D14", roughness=0.95)
    m_lamp = base.make_mat("BurrowLamp", "#FFD773", roughness=0.22, emission_hex="#FFC94D", emission_strength=1.55)

    base.add_ico_clay("BurrowMound", 0.56, (0, 0.08, 0.28), m_soil, scale=(1.15, 1.0, 0.68), subdiv=2, wobble=0.025, seed=160)
    base.add_beveled_cyl("HoleDark", 0.26, 0.26, 0.18, (0, -0.44, 0.24), m_hole, verts=10, bevel_w=0.02, bevel_segs=1, rot=(90, 0, 0))
    base.add_torus("RootArch", 0.30, 0.068, (0, -0.44, 0.24), m_root, maj_segs=14, min_segs=6, rot=(90, 0, 0))
    base.add_uv_sphere("Emissive_BurrowLamp", 0.068, (0.30, -0.46, 0.38), m_lamp, segs=8, rings=5)
    base.normalize_and_export("root_burrow.glb", ground_to_zero=True, max_radius=0.82, icon_name="icon_root_burrow.png", icon_cam_dist=1.80, icon_pitch=22.0)


def build_mole():
    base.clear_scene()
    m_fur = base.make_mat("MoleFur", "#6E4B35", roughness=0.84)
    m_nose = base.make_mat("MoleNose", "#F2A0A0", roughness=0.68)
    m_hat = base.make_mat("MoleHat", "#F2C14E", roughness=0.45)
    m_lamp = base.make_mat("MoleLamp", "#FFF6B2", roughness=0.18, emission_hex="#FFF08A", emission_strength=2.1)

    cx, cy, cz = 0.0, -0.50, 0.02
    base.add_uv_sphere("MoleBody", 0.15, (cx, cy, cz + 0.13), m_fur, scale=(1.05, 1.0, 1.15), segs=10, rings=7)
    base.add_uv_sphere("MoleNose", 0.036, (cx, cy - 0.145, cz + 0.17), m_nose, segs=7, rings=4)
    base.add_uv_sphere("MinerHat", 0.115, (cx, cy, cz + 0.27), m_hat, scale=(1.1, 1.1, 0.62), segs=10, rings=6)
    base.add_beveled_cyl("HatBrim", 0.145, 0.145, 0.026, (cx, cy - 0.02, cz + 0.24), m_hat, verts=12, bevel_w=0.008, bevel_segs=1)
    base.add_uv_sphere("Emissive_HatLamp", 0.038, (cx, cy - 0.11, cz + 0.28), m_lamp, segs=7, rings=4)
    base.normalize_and_export("mole.glb", ground_to_zero=False, max_radius=0.72, ao_ground_z=0.0)


# ============================================================
# v3.0 Vertical Sky Canopy Layer (layer = +1)
# ============================================================
def build_floating_cloud():
    base.clear_scene()
    m_cloud = base.make_mat("CloudWhite", "#FAFBFD", roughness=0.92)
    m_tint = base.make_mat("CloudSoft", "#E6EEF7", roughness=0.92)
    puffs = [
        (0.0, 0.0, 0.24, 0.34, m_cloud, (1.18, 1.02, 0.78)),
        (-0.34, -0.06, 0.18, 0.26, m_cloud, (1.08, 0.96, 0.76)),
        (0.35, 0.05, 0.19, 0.27, m_cloud, (1.10, 0.98, 0.78)),
        (-0.14, 0.22, 0.20, 0.22, m_tint, (1.0, 1.0, 0.72)),
        (0.18, -0.20, 0.16, 0.21, m_tint, (1.05, 0.96, 0.72)),
    ]
    for i, (px, py, pz, pr, mat, sc) in enumerate(puffs):
        base.add_ico_clay(f"CloudPuff_{i}", pr, (px, py, pz), mat, scale=sc, subdiv=2, wobble=0.015, seed=170 + i)
    base.normalize_and_export("floating_cloud.glb", ground_to_zero=False, max_radius=0.80, ao_ground_z=None, icon_name="icon_floating_cloud.png", icon_cam_dist=1.80, icon_pitch=20.0)


def build_mini_balloon():
    base.clear_scene()
    m_orange = base.make_mat("BalloonOrange", "#F29954", roughness=0.68)
    m_cream = base.make_mat("BalloonCream", "#FBF2E1", roughness=0.72)
    m_basket = base.make_mat("BalloonBasket", "#9A6B43", roughness=0.84)
    m_glow = base.make_mat("BalloonBurner", "#FFE78C", roughness=0.22, emission_hex="#FFD55C", emission_strength=1.9)

    prof = [(0.10, 0.36), (0.28, 0.56), (0.40, 0.84), (0.42, 1.04), (0.34, 1.24), (0.16, 1.38), (0.01, 1.42)]
    base.add_lathe("BalloonHull", prof, (0, 0, 0), m_orange, segs=14)
    base.add_torus("BalloonStripe", 0.415, 0.05, (0, 0, 0.94), m_cream, maj_segs=16, min_segs=6, scale=(1, 1, 1.2))
    base.add_beveled_box("Basket", (0.22, 0.18, 0.16), (0, 0, 0.10), m_basket, bevel_w=0.03, bevel_segs=1)
    base.add_uv_sphere("Emissive_Burner", 0.055, (0, 0, 0.28), m_glow, segs=8, rings=5)
    for sx in (-0.08, 0.08):
        for sy in (-0.06, 0.06):
            base.add_beveled_cyl(f"Rope_{sx}_{sy}", 0.010, 0.010, 0.22, (sx, sy, 0.27), m_basket, verts=5, bevel_w=0.0)
    base.normalize_and_export("mini_balloon.glb", ground_to_zero=True, max_radius=0.68, icon_name="icon_mini_balloon.png", icon_cam_dist=1.80, icon_pitch=16.0)


def build_sky_island():
    base.clear_scene()
    m_stone = base.make_mat("SkyStone", "#8E96A8", roughness=0.78)
    m_moss = base.make_mat("SkyMoss", "#82C09A", roughness=0.80)
    m_crystal = base.make_mat("SkyCrystal", "#8FF2FF", roughness=0.18, emission_hex="#72ECFF", emission_strength=1.7)

    base.add_beveled_cyl("IslandRock", 0.12, 0.62, 0.48, (0, 0, 0.18), m_stone, verts=7, bevel_w=0.04, bevel_segs=1)
    base.add_hex_prism("IslandCap", r_bot=0.62, r_top=0.60, height=0.14, z_center=0.44, mat=m_moss, bevel_w=0.04, bevel_segs=2)
    base.add_beveled_cyl("Emissive_SkyGem", 0.11, 0.02, 0.34, (-0.18, 0.08, 0.66), m_crystal, verts=6, bevel_w=0.012, bevel_segs=1)
    base.add_beveled_cyl("Emissive_SkyGem2", 0.075, 0.02, 0.22, (0.20, -0.10, 0.60), m_crystal, verts=6, bevel_w=0.01, bevel_segs=1, rot=(10, 12, 20))
    base.normalize_and_export("sky_island.glb", ground_to_zero=False, max_radius=0.76, ao_ground_z=None, icon_name="icon_sky_island.png", icon_cam_dist=1.80, icon_pitch=20.0)


def build_star_owl():
    base.clear_scene()
    m_body = base.make_mat("OwlBody", "#9AD1D9", roughness=0.76)
    m_belly = base.make_mat("OwlBelly", "#EFF9FA", roughness=0.78)
    m_beak = base.make_mat("OwlBeak", "#F2A65A", roughness=0.62)
    m_eye = base.make_mat("OwlEye", "#FFF299", roughness=0.18, emission_hex="#FFE873", emission_strength=1.8)

    cx, cy, cz = 0.06, -0.06, 0.50
    base.add_uv_sphere("OwlBody", 0.175, (cx, cy, cz + 0.16), m_body, scale=(1.0, 0.95, 1.18), segs=12, rings=8)
    base.add_uv_sphere("OwlBelly", 0.125, (cx, cy - 0.09, cz + 0.14), m_belly, scale=(0.9, 0.6, 0.95), segs=9, rings=6)
    base.add_beveled_cyl("OwlTuftL", 0.055, 0.012, 0.095, (cx - 0.10, cy, cz + 0.34), m_body, verts=5, bevel_w=0.01, bevel_segs=1, rot=(0, -24, 0))
    base.add_beveled_cyl("OwlTuftR", 0.055, 0.012, 0.095, (cx + 0.10, cy, cz + 0.34), m_body, verts=5, bevel_w=0.01, bevel_segs=1, rot=(0, 24, 0))
    base.add_uv_sphere("Emissive_OwlEyeL", 0.042, (cx - 0.065, cy - 0.14, cz + 0.22), m_eye, segs=8, rings=5)
    base.add_uv_sphere("Emissive_OwlEyeR", 0.042, (cx + 0.065, cy - 0.14, cz + 0.22), m_eye, segs=8, rings=5)
    base.add_beveled_cyl("OwlBeak", 0.032, 0.005, 0.065, (cx, cy - 0.18, cz + 0.18), m_beak, verts=5, bevel_w=0.004, bevel_segs=1, rot=(-90, 0, 0))
    base.normalize_and_export("star_owl.glb", ground_to_zero=False, max_radius=0.68, ao_ground_z=cz)


def main():
    print("=== Generating v2.0 & v3.0 Cozy Clay GLBs + Studio 3D Icons ===")
    build_flower_red()
    build_flower_white()
    build_flower_pink()
    build_star_rose()
    build_forest_lake()
    build_spirit_treehouse()
    build_sakura_tree()
    build_capybara()
    build_snack_fish()
    build_snack_berry()
    build_underground_spring()
    build_glow_crystal()
    build_root_burrow()
    build_mole()
    build_floating_cloud()
    build_mini_balloon()
    build_sky_island()
    build_star_owl()
    print("=== All 18 v2/v3 GLBs & 11 3D icons completed! ===")


if __name__ == "__main__":
    main()

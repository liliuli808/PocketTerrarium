"""
Batch 2 — Hero Pixar/Nendoroid Stop-Motion Clay Animals sculpted in live Blender 4.2 MCP:
  - cat.glb (curled smiling orange tabby with stripes, cream paws, pink inner ears)
  - capybara.glb (circular Japanese stone onsen bath + serene capybara + yuzu orange on head!)
  - frog.glb (smiling plump frog on notched glossy lilypad with pink lotus bud)
  - mole.glb (adorable mole wearing glowing miner's headlamp helmet & pink paws)
  - star_owl.glb (feathered plump owl with ear tufts, big glossy eyes & scalloped chest feathers)
Note: -Y in Blender maps to +Z (front facing camera) in Godot glTF export!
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


def build_cat():
    mc.clean_scene_keep_mcp()
    m_orange = mc.make_mat("CatOrange", "#EE9446", roughness=0.78)
    m_stripe = mc.make_mat("CatStripe", "#C46322", roughness=0.80)
    m_cream = mc.make_mat("CatCream", "#FFF2DA", roughness=0.80)
    m_pink = mc.make_mat("CatPink", "#F49EA8", roughness=0.72)
    m_dark = mc.make_mat("CatDark", "#3B2418", roughness=0.32)
    m_cheek = mc.make_mat("CatBlush", "#F7A098", roughness=0.78)

    # 1. Plump loaf-sitting curled body
    mc.add_sphere("Body", 0.30, (0.0, 0.06, 0.21), m_orange, scale=(1.08, 1.24, 0.78), segs=20, rings=14, wobble=0.008, seed=1)
    mc.add_sphere("Chest", 0.20, (0.0, -0.17, 0.20), m_cream, scale=(0.94, 0.76, 0.88), segs=16, rings=12)

    # Sculpted curved tabby stripes across back
    for i, (by, bz, scx) in enumerate([(-0.02, 0.38, 0.96), (0.11, 0.39, 1.04), (0.24, 0.35, 0.92)]):
        mc.add_torus(
            f"BackStripe_{i}",
            0.22 * scx,
            0.032,
            (0.0, by, bz - 0.14),
            m_stripe,
            maj_segs=20,
            min_segs=8,
            scale=(1.15, 0.35, 0.86),
            rot=(0, 0, 0),
        )

    # Two cute tucked cream front paws resting neatly forward
    for sx in (-0.11, 0.11):
        mc.add_sphere(f"Paw_{sx:+.2f}", 0.088, (sx, -0.28, 0.072), m_cream, scale=(0.92, 1.22, 0.68), segs=14, rings=10)
        mc.add_sphere(f"PawToe_{sx:+.2f}", 0.038, (sx, -0.35, 0.058), m_cream, scale=(1.2, 0.8, 0.7), segs=10, rings=7)

    # 2. Big adorable round head tilted gently up & forward (-Y)
    hx, hy, hz = 0.0, -0.18, 0.43
    mc.add_sphere("Head", 0.245, (hx, hy, hz), m_orange, scale=(1.12, 1.02, 0.94), segs=22, rings=16, wobble=0.006, seed=2)
    # Soft cream muzzle cheeks
    mc.add_sphere("MuzzleL", 0.088, (-0.055, hy - 0.185, hz - 0.055), m_cream, scale=(1.05, 0.85, 0.82), segs=12, rings=9)
    mc.add_sphere("MuzzleR", 0.088, (0.055, hy - 0.185, hz - 0.055), m_cream, scale=(1.05, 0.85, 0.82), segs=12, rings=9)
    mc.add_sphere("Chin", 0.068, (0.0, hy - 0.165, hz - 0.105), m_cream, scale=(1.1, 0.8, 0.72), segs=10, rings=7)

    # 3 cute forehead tabby stripes clearly sculpted on the brow
    for fi, (fx, rotz) in enumerate([(-0.072, 16), (0.0, 0), (0.072, -16)]):
        mc.add_sphere(f"HeadStripe_{fi}", 0.038, (fx, hy - 0.145, hz + 0.185), m_stripe, scale=(0.48, 2.35, 0.42), rot=(36, 0, rotz), segs=12, rings=8)

    # Triangular pointed cat ears with soft pink inner ear bowls
    for side in (-1, 1):
        ex = side * 0.165
        mc.add_cyl(f"EarOut_{side}", 0.095, 0.018, 0.17, (ex, hy + 0.01, hz + 0.20), m_orange, segs=12, rot=(-8, side * 22, 0), bevel_w=0.015, bevel_segs=2)
        mc.add_cyl(f"EarIn_{side}", 0.062, 0.012, 0.12, (ex * 0.97, hy - 0.032, hz + 0.19), m_pink, segs=10, rot=(-12, side * 22, 0), bevel_w=0.008, bevel_segs=1)

    # Happy closed smiling arc eyes (^ ^) + rosy cheeks + tiny pink heart nose
    for side in (-1, 1):
        ex = side * 0.098
        eye_pts = [
            (Vector((ex - 0.042, hy - 0.222, hz + 0.005)), 0.013),
            (Vector((ex, hy - 0.242, hz + 0.028)), 0.014),
            (Vector((ex + 0.042, hy - 0.222, hz + 0.005)), 0.013),
        ]
        mc.add_tube(f"SmileEye_{side}", eye_pts, m_dark, segs=8)
        mc.add_sphere(f"Blush_{side}", 0.044, (side * 0.155, hy - 0.192, hz - 0.048), m_cheek, scale=(1.2, 0.45, 0.72), segs=10, rings=7)

    mc.add_sphere("Nose", 0.028, (0.0, hy - 0.246, hz - 0.028), m_pink, scale=(1.25, 0.85, 0.92), segs=10, rings=7)
    # Cute delicate whiskers anchored cleanly into the cream cheeks (2 per cheek)
    for side in (-1, 1):
        for wi, (dz, ang) in enumerate([(-0.044, 5), (-0.068, -6)]):
            p0 = Vector((side * 0.115, hy - 0.195, hz + dz))
            p1 = Vector((side * 0.215, hy - 0.188, hz + dz + math.sin(math.radians(ang)) * 0.075))
            mc.add_tube(f"Whisker_{side}_{wi}", [(p0, 0.0055), (p1, 0.0035)], m_dark, segs=6)

    # 3. Curled plump striped tail wrapping playfully upward on the right side!
    tail_pts = [
        (Vector((0.02, 0.36, 0.14)), 0.068),
        (Vector((0.22, 0.34, 0.13)), 0.064),
        (Vector((0.36, 0.16, 0.18)), 0.060),
        (Vector((0.38, -0.02, 0.32)), 0.056),
        (Vector((0.34, -0.06, 0.46)), 0.052),
    ]
    mc.add_tube("Tail", tail_pts, m_orange, segs=12)
    # Tail stripes rings
    for ti, idx in enumerate([1, 2, 3]):
        tp, tr = tail_pts[idx]
        mc.add_sphere(f"TailRing_{ti}", tr * 1.08, tp, m_stripe, scale=(1.05, 1.05, 0.62), segs=12, rings=8)
    mc.add_sphere("TailTip", 0.056, tail_pts[-1][0], m_cream, segs=12, rings=8)

    return mc.export_glb(
        "cat.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=6800,
        preview_name="p2_cat.png",
        preview_yaw=16.0,
        preview_pitch=18.0,
    )


def build_capybara():
    """Iconic Sakura Onsen Capybara soaking in a circular Japanese stone hot-spring tub with an orange on its head!"""
    mc.clean_scene_keep_mcp()
    m_stone_a = mc.make_mat("OnsenStoneA", "#E6DAC5", roughness=0.82)
    m_stone_b = mc.make_mat("OnsenStoneB", "#D3C4AC", roughness=0.84)
    m_stone_in = mc.make_mat("OnsenInner", "#B8A994", roughness=0.88)
    m_water = mc.make_mat("OnsenWater", "#76D6E4", roughness=0.06, alpha=0.84, coat=0.65)
    m_foam = mc.make_mat("OnsenFoam", "#F0FCFF", roughness=0.18, alpha=0.85)
    m_capy = mc.make_mat("CapyBody", "#AE7A50", roughness=0.82)
    m_capy_snout = mc.make_mat("CapySnout", "#94633E", roughness=0.84)
    m_dark = mc.make_mat("CapyDark", "#332014", roughness=0.28)
    m_yuzu = mc.make_mat("YuzuOrange", "#F6821E", roughness=0.45, coat=0.35)
    m_leaf = mc.make_mat("YuzuLeaf", "#5DA642", roughness=0.72)
    m_petal = mc.make_mat("OnsenPetal", "#FFB8D0", roughness=0.56)
    m_steam = mc.make_mat("OnsenSteam", "#FFFFFF", roughness=0.92, alpha=0.42)

    # 1. Circular Japanese stone onsen bath tub (solid lower ring + 14 sculpted rounded stone coping blocks!)
    mc.add_cyl("TubBase", 0.56, 0.58, 0.24, (0.0, 0.0, 0.12), m_stone_b, segs=24, bevel_w=0.03, bevel_segs=2)
    mc.add_cyl("TubInterior", 0.45, 0.45, 0.12, (0.0, 0.0, 0.12), m_stone_in, segs=20, bevel_w=0.01, bevel_segs=1)

    # 14 smooth rounded carved stone coping bricks crowning the tub rim
    n_stones = 14
    for i in range(n_stones):
        a = (i / n_stones) * math.tau
        rx, ry = math.cos(a) * 0.50, math.sin(a) * 0.50
        smat = m_stone_a if i % 2 == 0 else m_stone_b
        mc.add_box(
            f"CopingStone_{i}",
            (0.22, 0.15, 0.11),
            (rx, ry, 0.255),
            smat,
            rot=(0, 0, math.degrees(a) + 90),
            bevel_w=0.038,
            bevel_segs=2,
        )

    # Shimmering steaming onsen spring water + ripples + floating pink sakura petals
    mc.add_cyl("OnsenPool", 0.46, 0.46, 0.06, (0.0, 0.0, 0.23), m_water, segs=24, bevel_w=0.008, bevel_segs=1)
    mc.add_torus("Ripple1", 0.34, 0.014, (0.0, 0.0, 0.262), m_foam, maj_segs=24, min_segs=6, scale=(1.0, 1.0, 0.25))
    mc.add_torus("Ripple2", 0.24, 0.012, (0.0, -0.02, 0.264), m_foam, maj_segs=20, min_segs=6, scale=(1.0, 1.0, 0.25))

    for pi, (px, py, rz) in enumerate([(-0.32, -0.18, 20), (0.30, -0.14, -40), (0.22, 0.24, 75), (-0.24, 0.26, 130)]):
        mc.add_sphere(f"FloatingPetal_{pi}", 0.036, (px, py, 0.268), m_petal, scale=(1.4, 0.9, 0.22), rot=(0, 0, rz), segs=8, rings=5)

    # 2. Serene plump Capybara soaking blissfully in center!
    mc.add_sphere("CapyTorso", 0.25, (0.0, 0.06, 0.28), m_capy, scale=(1.06, 1.24, 0.86), segs=20, rings=14, wobble=0.006, seed=11)
    # Iconic big cute rounded box-oval capybara head + snout facing -Y!
    hx, hy, hz = 0.0, -0.06, 0.52
    mc.add_sphere("CapyHead", 0.195, (hx, hy + 0.04, hz), m_capy, scale=(0.98, 1.15, 0.92), segs=20, rings=14)
    mc.add_box("CapySnout", (0.23, 0.24, 0.18), (hx, hy - 0.12, hz - 0.025), m_capy_snout, bevel_w=0.075, bevel_segs=3)

    # Tiny rounded ears tucked back on sides of head
    for side in (-1, 1):
        mc.add_sphere(f"CapyEar_{side}", 0.048, (side * 0.145, hy + 0.09, hz + 0.125), m_capy_snout, scale=(0.65, 0.95, 1.05), rot=(0, side * 20, 0), segs=12, rings=8)

    # Zen blissful squinty closed eyes (horizontal serene lines!) + nostrils + tiny smile
    for side in (-1, 1):
        ex = side * 0.108
        eye_pts = [
            (Vector((ex - 0.034, hy - 0.12, hz + 0.025)), 0.011),
            (Vector((ex, hy - 0.132, hz + 0.022)), 0.012),
            (Vector((ex + 0.034, hy - 0.12, hz + 0.025)), 0.011),
        ]
        mc.add_tube(f"ZenEye_{side}", eye_pts, m_dark, segs=8)
        mc.add_sphere(f"Nostril_{side}", 0.016, (side * 0.042, hy - 0.238, hz + 0.005), m_dark, scale=(1.2, 0.6, 0.75), segs=8, rings=5)

    # Tiny happy mouth line
    mouth_pts = [
        (Vector((-0.035, hy - 0.234, hz - 0.060)), 0.008),
        (Vector((0.0, hy - 0.240, hz - 0.068)), 0.009),
        (Vector((0.035, hy - 0.234, hz - 0.060)), 0.008),
    ]
    mc.add_tube("CapyMouth", mouth_pts, m_dark, segs=6)

    # 3. Signature bright tangerine / yuzu orange + tiny green leaf balanced right on top of head!
    yx, yy, yz = 0.0, hy + 0.01, hz + 0.235
    mc.add_sphere("YuzuFruit", 0.072, (yx, yy, yz), m_yuzu, scale=(1.08, 1.08, 0.88), segs=16, rings=12)
    mc.add_cyl("YuzuStem", 0.008, 0.006, 0.035, (yx, yy, yz + 0.072), m_leaf, segs=6, bevel_w=0.0)
    mc.add_sphere("YuzuLeaf", 0.038, (yx + 0.034, yy, yz + 0.082), m_leaf, scale=(1.45, 0.72, 0.28), rot=(0, -24, 15), segs=10, rings=6)

    # 4. Delicate curling white onsen steam puffs rising behind the bath
    for si, (sx, sy, sz, sr) in enumerate([
        (-0.28, 0.18, 0.44, 0.085),
        (-0.34, 0.22, 0.62, 0.105),
        (0.30, 0.16, 0.48, 0.090),
        (0.36, 0.20, 0.68, 0.115),
    ]):
        mc.add_sphere(f"SteamPuff_{si}", sr, (sx, sy, sz), m_steam, scale=(1.0, 0.92, 1.18), segs=12, rings=8)

    return mc.export_glb(
        "capybara.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=7600,
        preview_name="p2_capybara.png",
        preview_yaw=18.0,
        preview_pitch=22.0,
    )


def build_frog():
    """Plump smiling pond frog sitting on a sculpted notched emerald lilypad with a pink lotus blossom."""
    mc.clean_scene_keep_mcp()
    m_pad = mc.make_mat("LilyPad", "#5FA847", roughness=0.62, coat=0.22)
    m_pad_lt = mc.make_mat("LilyPadVein", "#7CC05E", roughness=0.68)
    m_frog = mc.make_mat("FrogGreen", "#70B54B", roughness=0.58, coat=0.18)
    m_belly = mc.make_mat("FrogBelly", "#E5F4C2", roughness=0.72)
    m_eye = mc.make_mat("FrogEye", "#201A16", roughness=0.10, coat=0.80)
    m_shine = mc.make_mat("EyeShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.4)
    m_blush = mc.make_mat("FrogBlush", "#F7A2A8", roughness=0.72)
    m_lotus = mc.make_mat("LotusPink", "#F9A8C6", roughness=0.55)
    m_lotus_c = mc.make_mat("LotusGold", "#FFE066", roughness=0.50)

    # 1. Sculpted notched round lilypad (V-notch at front-right using bmesh!)
    bm = bmesh.new()
    segs = 26
    r_pad = 0.56
    h_pad = 0.048
    notch_ang = math.radians(-38)
    notch_half = math.radians(15)
    top_center = bm.verts.new((0.0, 0.0, h_pad * 0.8))
    bot_center = bm.verts.new((0.0, 0.0, 0.0))
    top_ring = []
    bot_ring = []
    for i in range(segs):
        a = notch_ang + notch_half + (i / (segs - 1)) * (math.tau - 2.0 * notch_half)
        wavy_z = math.sin(a * 5.0) * 0.008
        rr = r_pad * (0.98 + 0.03 * math.cos(a * 3.0))
        x, y = math.cos(a) * rr, math.sin(a) * rr
        top_ring.append(bm.verts.new((x, y, h_pad + wavy_z)))
        bot_ring.append(bm.verts.new((x * 0.96, y * 0.96, 0.0)))

    # Connect radial sectors & notch edges
    for i in range(segs - 1):
        bm.faces.new((top_center, top_ring[i], top_ring[i + 1]))
        bm.faces.new((bot_center, bot_ring[i + 1], bot_ring[i]))
        bm.faces.new((bot_ring[i], bot_ring[i + 1], top_ring[i + 1], top_ring[i]))
    # Notch walls back to center
    bm.faces.new((bot_center, bot_ring[0], top_ring[0], top_center))
    bm.faces.new((bot_ring[-1], bot_center, top_center, top_ring[-1]))
    mc.link_mesh_obj("LilyPad", bm, m_pad, loc=(0, 0, 0), smooth=True)

    # Tiny cute pink lotus flower perched on left-back rim of lilypad
    lx, ly, lz = -0.34, 0.16, 0.065
    mc.add_sphere("LotusCore", 0.045, (lx, ly, lz + 0.025), m_lotus_c, segs=10, rings=7)
    for p in range(6):
        a = (p / 6.0) * math.tau
        mc.add_sphere(
            f"LotusPetal_{p}",
            0.052,
            (lx + math.cos(a) * 0.055, ly + math.sin(a) * 0.055, lz + 0.02),
            m_lotus,
            scale=(1.25, 0.72, 0.95),
            rot=(28, 0, math.degrees(a) + 90),
            segs=10,
            rings=6,
        )

    # 2. Plump joyful clay frog sitting proudly in center!
    mc.add_sphere("FrogBody", 0.24, (0.02, 0.02, 0.21), m_frog, scale=(1.12, 1.05, 0.86), segs=20, rings=14)
    mc.add_sphere("FrogBelly", 0.19, (0.02, -0.09, 0.19), m_belly, scale=(1.02, 0.82, 0.78), segs=16, rings=12)

    # Folded chunky hind legs + tiny cute front hands
    for side in (-1, 1):
        mc.add_sphere(f"Haunch_{side}", 0.135, (0.02 + side * 0.21, 0.08, 0.14), m_frog, scale=(0.82, 1.24, 0.82), rot=(0, 0, side * -18), segs=14, rings=10)
        mc.add_sphere(f"BackFoot_{side}", 0.075, (0.02 + side * 0.24, -0.06, 0.072), m_frog, scale=(1.1, 1.35, 0.42), segs=10, rings=7)
        mc.add_sphere(f"FrontArm_{side}", 0.065, (0.02 + side * 0.12, -0.17, 0.11), m_frog, scale=(0.82, 0.95, 1.25), rot=(15, 0, 0), segs=12, rings=8)
        mc.add_sphere(f"FrontHand_{side}", 0.055, (0.02 + side * 0.12, -0.22, 0.068), m_frog, scale=(1.15, 1.15, 0.42), segs=10, rings=7)

    # Big expressive frog head + twin eye domes + bright sparkling eyes!
    fx, fy, fz = 0.02, -0.05, 0.36
    mc.add_sphere("FrogHead", 0.205, (fx, fy, fz), m_frog, scale=(1.22, 1.04, 0.74), segs=20, rings=14)
    for side in (-1, 1):
        ex = fx + side * 0.125
        mc.add_sphere(f"EyeDome_{side}", 0.092, (ex, fy - 0.04, fz + 0.115), m_frog, segs=14, rings=10)
        mc.add_sphere(f"EyePupil_{side}", 0.062, (ex, fy - 0.095, fz + 0.122), m_eye, segs=14, rings=10)
        mc.add_sphere(f"Emissive_EyeShine_{side}", 0.020, (ex + 0.022, fy - 0.145, fz + 0.148), m_shine, segs=8, rings=6)
        mc.add_sphere(f"Blush_{side}", 0.045, (fx + side * 0.175, fy - 0.135, fz - 0.025), m_blush, scale=(1.1, 0.5, 0.65), segs=10, rings=7)

    # Smooth cheerful frog smile curve (zero polygon kink)
    smile_pts = [
        (Vector((fx - 0.115, fy - 0.172, fz - 0.008)), 0.011),
        (Vector((fx - 0.058, fy - 0.202, fz - 0.030)), 0.012),
        (Vector((fx, fy - 0.212, fz - 0.038)), 0.012),
        (Vector((fx + 0.058, fy - 0.202, fz - 0.030)), 0.012),
        (Vector((fx + 0.115, fy - 0.172, fz - 0.008)), 0.011),
    ]
    mc.add_tube("FrogSmile", smile_pts, m_eye, segs=10)

    return mc.export_glb(
        "frog.glb",
        ground_to_zero=True,
        max_radius=0.62,
        max_tris=6400,
        preview_name="p2_frog.png",
        preview_yaw=16.0,
        preview_pitch=22.0,
    )


def build_mole():
    """Adorable chubby miner mole wearing a golden safety helmet with glowing headlamp & cute pink digging paws!"""
    mc.clean_scene_keep_mcp()
    m_fur = mc.make_mat("MoleFur", "#765440", roughness=0.86)
    m_belly = mc.make_mat("MoleBelly", "#EBD6BD", roughness=0.84)
    m_pink = mc.make_mat("MolePink", "#F2A0A8", roughness=0.72)
    m_helmet = mc.make_mat("MinerHelmet", "#E9B349", roughness=0.38, coat=0.32)
    m_strap = mc.make_mat("HelmetStrap", "#6C482E", roughness=0.82)
    m_metal = mc.make_mat("LampHousing", "#8D857C", roughness=0.36, metallic=0.65)
    m_glow = mc.make_mat("LampGlow", "#FFF2A6", roughness=0.10, emission_hex="#FFE270", emission_strength=3.0)
    m_dark = mc.make_mat("MoleEye", "#231812", roughness=0.12, coat=0.75)
    m_shine = mc.make_mat("MoleShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.4)
    m_dirt = mc.make_mat("MoleDirt", "#63412A", roughness=0.92)

    # 1. Soft earthy mound collar at base
    mc.add_torus("EarthMound", 0.30, 0.095, (0.0, 0.0, 0.065), m_dirt, maj_segs=20, min_segs=10, scale=(1.08, 0.96, 0.72))

    # 2. Chubby adorable mole body + cream tummy
    mc.add_sphere("MoleBody", 0.25, (0.0, 0.02, 0.24), m_fur, scale=(1.04, 0.98, 1.08), segs=20, rings=14)
    mc.add_sphere("MoleTummy", 0.17, (0.0, -0.14, 0.20), m_belly, scale=(0.94, 0.65, 0.92), segs=16, rings=10)

    # Plump head + soft cream snout + rosy button nose
    hx, hy, hz = 0.0, -0.02, 0.45
    mc.add_sphere("MoleHead", 0.215, (hx, hy, hz), m_fur, scale=(1.06, 1.02, 0.94), segs=20, rings=14)
    mc.add_sphere("MoleSnout", 0.115, (hx, hy - 0.155, hz - 0.045), m_belly, scale=(1.15, 0.95, 0.78), segs=16, rings=10)
    mc.add_sphere("MoleNose", 0.048, (hx, hy - 0.255, hz - 0.025), m_pink, scale=(1.18, 0.90, 0.92), segs=12, rings=8)

    # Glossy bead eyes + sparkle dots + smiling mouth
    for side in (-1, 1):
        ex = side * 0.095
        mc.add_sphere(f"MoleEye_{side}", 0.028, (ex, hy - 0.188, hz + 0.015), m_dark, segs=10, rings=8)
        mc.add_sphere(f"Emissive_MoleShine_{side}", 0.009, (ex + 0.009, hy - 0.212, hz + 0.026), m_shine, segs=6, rings=5)

    smile_pts = [
        (Vector((-0.055, hy - 0.228, hz - 0.072)), 0.008),
        (Vector((0.0, hy - 0.242, hz - 0.085)), 0.009),
        (Vector((0.055, hy - 0.228, hz - 0.072)), 0.008),
    ]
    mc.add_tube("MoleSmile", smile_pts, m_dark, segs=6)

    # Cute pink digging paws resting forward on the dirt mound
    for side in (-1, 1):
        mc.add_sphere(f"MoleArm_{side}", 0.085, (side * 0.21, -0.14, 0.20), m_fur, scale=(0.85, 1.15, 0.85), segs=12, rings=8)
        mc.add_sphere(f"MolePaw_{side}", 0.078, (side * 0.22, -0.23, 0.145), m_pink, scale=(1.08, 1.15, 0.56), rot=(15, 0, side * -12), segs=12, rings=8)

    # 3. Vintage golden miner's hard hat with rim, center ridge, leather strap & GLOWING HEADLAMP!
    hel_z = hz + 0.125
    helmet_prof = [
        (0.248, -0.02),
        (0.255, 0.005),
        (0.218, 0.03),
        (0.202, 0.08),
        (0.162, 0.14),
        (0.095, 0.185),
        (0.015, 0.20),
    ]
    mc.add_lathe("MinerHelmet", helmet_prof, (hx, hy + 0.01, hel_z), m_helmet, segs=22)
    # Center helmet crest ridge
    mc.add_box("HelmetCrest", (0.046, 0.34, 0.055), (hx, hy + 0.01, hel_z + 0.175), m_helmet, bevel_w=0.020, bevel_segs=2)
    # Dark headlamp strap wrapping helmet
    mc.add_torus("HelmetStrap", 0.212, 0.016, (hx, hy + 0.01, hel_z + 0.055), m_strap, maj_segs=22, min_segs=8)
    # Headlamp metal ring + bright warm glowing bulb right on the forehead!
    mc.add_cyl("LampBody", 0.068, 0.058, 0.065, (hx, hy - 0.215, hel_z + 0.075), m_metal, segs=16, rot=(90, 0, 0), bevel_w=0.012, bevel_segs=2)
    mc.add_sphere("Emissive_Headlamp", 0.054, (hx, hy - 0.248, hel_z + 0.075), m_glow, scale=(1.0, 0.55, 1.0), segs=14, rings=10)

    return mc.export_glb(
        "mole.glb",
        ground_to_zero=True,
        max_radius=0.52,
        max_tris=6800,
        preview_name="p2_mole.png",
        preview_yaw=18.0,
        preview_pitch=16.0,
    )


def build_star_owl():
    """Plump feathered storybook owl with ear tufts, scalloped chest feathers, big soulful eyes & golden beak."""
    mc.clean_scene_keep_mcp()
    m_brown = mc.make_mat("OwlBrown", "#9A6B46", roughness=0.84)
    m_dark_b = mc.make_mat("OwlWing", "#744D31", roughness=0.86)
    m_cream = mc.make_mat("OwlCream", "#F5E7CE", roughness=0.82)
    m_beak = mc.make_mat("OwlBeak", "#ECA638", roughness=0.52)
    m_amber = mc.make_mat("OwlAmber", "#E5A53A", roughness=0.18, emission_hex="#FFD26A", emission_strength=0.65)
    m_pupil = mc.make_mat("OwlPupil", "#1C1410", roughness=0.08, coat=0.85)
    m_shine = mc.make_mat("OwlShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.6)

    # 1. Plump oval feathered owl body + clean projecting cream chest
    mc.add_sphere("OwlBody", 0.265, (0.0, 0.0, 0.30), m_brown, scale=(0.98, 0.94, 1.12), segs=22, rings=16)
    mc.add_sphere("OwlBelly", 0.205, (0.0, -0.118, 0.26), m_cream, scale=(0.86, 0.72, 0.96), segs=18, rings=12)

    # Cute rows of scalloped brown feather flecks across the cream chest!
    for row_z, xs in [(0.34, [-0.07, 0.0, 0.07]), (0.26, [-0.10, -0.035, 0.035, 0.10]), (0.18, [-0.065, 0.0, 0.065])]:
        for fi, fx in enumerate(xs):
            fy = -0.118 - math.sqrt(max(0.005, 0.165**2 - fx**2)) * 0.88
            mc.add_sphere(f"Feather_{row_z:.2f}_{fi}", 0.025, (fx, fy, row_z), m_dark_b, scale=(1.15, 0.42, 0.72), segs=8, rings=6)

    # Sculpted folded layered wings hugging both flanks + cute tail fan
    for side in (-1, 1):
        mc.add_sphere(f"WingMain_{side}", 0.19, (side * 0.23, 0.02, 0.29), m_dark_b, scale=(0.45, 0.88, 1.18), rot=(10, side * -12, side * 14), segs=16, rings=12)
        mc.add_sphere(f"WingTip_{side}", 0.11, (side * 0.21, 0.10, 0.15), m_brown, scale=(0.42, 0.85, 1.15), rot=(22, side * -14, side * 18), segs=12, rings=8)
    mc.add_sphere("TailFan", 0.12, (0.0, 0.24, 0.13), m_dark_b, scale=(1.15, 0.55, 0.82), rot=(32, 0, 0), segs=12, rings=8)

    # 2. Big adorable owl head + twin feathered ear tufts + cream heart facial discs
    hx, hy, hz = 0.0, -0.02, 0.56
    mc.add_sphere("OwlHead", 0.235, (hx, hy, hz), m_brown, scale=(1.08, 0.98, 0.90), segs=22, rings=16)

    for side in (-1, 1):
        # Fluffy ear tufts
        mc.add_cyl(f"EarTuft_{side}", 0.068, 0.014, 0.15, (side * 0.175, hy + 0.01, hz + 0.18), m_dark_b, segs=10, rot=(-10, side * 26, 0), bevel_w=0.010, bevel_segs=1)
        # Cream facial feather disc
        ex = side * 0.098
        mc.add_sphere(f"FaceDisc_{side}", 0.108, (ex, hy - 0.168, hz + 0.015), m_cream, scale=(1.02, 0.48, 1.02), segs=14, rings=10)
        # Big soulful amber iris + glossy dark pupil + specular starlight shine!
        mc.add_sphere(f"Emissive_Iris_{side}", 0.066, (ex, hy - 0.205, hz + 0.018), m_amber, scale=(1.0, 0.55, 1.0), segs=14, rings=10)
        mc.add_sphere(f"Pupil_{side}", 0.046, (ex, hy - 0.232, hz + 0.018), m_pupil, scale=(1.0, 0.58, 1.0), segs=12, rings=8)
        mc.add_sphere(f"Emissive_Shine_{side}", 0.016, (ex + 0.018, hy - 0.256, hz + 0.036), m_shine, segs=8, rings=6)

    # Cute hooked golden beak + perched little golden feet
    mc.add_cyl("OwlBeak", 0.044, 0.008, 0.085, (0.0, hy - 0.228, hz - 0.042), m_beak, segs=10, rot=(112, 0, 0), bevel_w=0.006, bevel_segs=1)
    for side in (-1, 1):
        for ti, dx in enumerate([-0.025, 0.0, 0.025]):
            mc.add_sphere(f"Foot_{side}_{ti}", 0.026, (side * 0.095 + dx, -0.06, 0.028), m_beak, scale=(0.8, 1.55, 0.72), segs=8, rings=6)

    return mc.export_glb(
        "star_owl.glb",
        ground_to_zero=True,
        max_radius=0.44,
        max_tris=7200,
        preview_name="p2_star_owl.png",
        preview_yaw=14.0,
        preview_pitch=16.0,
    )


def run_batch2():
    res = []
    res.append(build_cat())
    res.append(build_capybara())
    res.append(build_frog())
    res.append(build_mole())
    res.append(build_star_owl())
    mc.clean_scene_keep_mcp()
    return res

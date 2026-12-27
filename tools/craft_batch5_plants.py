"""
Batch 5 — 7 Missing Plant Assets sculpted in live Blender 5.2 MCP:
  - clover.glb       (四叶草苗 — plush 4-leaf clover cluster with dew accents)
  - daisy.glb        (小雏菊 — cream-white petal daisies with plump golden domes)
  - willow.glb       (微风垂柳 — leaning mossy willow with cascading drooping vine drapes)
  - lavender.glb     (薰衣草丛 — fanning spikes of plump violet/lilac bud whorls)
  - maple_tree.glb   (红叶小枫树 — autumn crimson/amber layered canopy + falling leaves)
  - lily_bell.glb    (铃兰夜光草 — nodding glowing pearly-cyan bell blossoms)
  - golden_ginkgo.glb (黄金银杏神树 — majestic sacred golden ginkgo with glowing shrine motes)
Note: -Y in Blender maps to +Z (front facing camera) in Godot glTF export.
"""

import math
import os
import random
import sys
from mathutils import Vector

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc

mc.PREVIEW_DIR = "/home/jichi/.gemini/antigravity/brain/8634f980-a60c-465e-a36b-075faf8cda36/scratch/blender_previews"
os.makedirs(mc.PREVIEW_DIR, exist_ok=True)


def _add_heart_leaflet(prefix, center, yaw_rad, pitch_rad, leaflet_r, mat):
    """Build one plump heart-shaped clover leaflet from two snugly overlapping soft clay lobes."""
    cx, cy, cz = center
    fwd = Vector((math.cos(yaw_rad) * math.cos(pitch_rad), math.sin(yaw_rad) * math.cos(pitch_rad), math.sin(pitch_rad)))
    side = Vector((-math.sin(yaw_rad), math.cos(yaw_rad), 0.0))
    for s_idx, sgn in enumerate((-1.0, 1.0)):
        lobe_pos = Vector((cx, cy, cz)) + fwd * (leaflet_r * 0.62) + side * (sgn * leaflet_r * 0.34)
        rot_z = math.degrees(yaw_rad) + sgn * 16.0
        rot_y = -math.degrees(pitch_rad) - 10.0
        mc.add_sphere(
            f"{prefix}_{s_idx}",
            leaflet_r * 0.66,
            lobe_pos,
            mat,
            scale=(1.28, 0.90, 0.34),
            rot=(0.0, rot_y, rot_z),
            segs=10,
            rings=7,
        )


def build_clover():
    mc.clean_scene_keep_mcp()
    m_moss = mc.make_mat("CloverMoss", "#6DA454", roughness=0.86)
    m_stem = mc.make_mat("CloverStem", "#5E9A4A", roughness=0.80)
    m_leaf_a = mc.make_mat("CloverLeafA", "#78B85C", roughness=0.72)
    m_leaf_b = mc.make_mat("CloverLeafB", "#94CE70", roughness=0.68)
    m_dew = mc.make_mat("CloverDew", "#C8F3FF", roughness=0.08, coat=0.85, alpha=0.86)
    m_bud = mc.make_mat("CloverBud", "#FFF1A8", roughness=0.65)

    # Cozy soft mossy mound base
    mc.add_sphere("MossPad", 0.34, (0.0, 0.0, 0.048), m_moss, scale=(1.34, 1.26, 0.30), segs=16, rings=10, wobble=0.012, seed=501)
    for mi, (mx, my, mr) in enumerate([(-0.26, -0.14, 0.12), (0.28, -0.10, 0.11), (-0.06, 0.24, 0.12)]):
        mc.add_ico(f"MossBump_{mi}", mr, (mx, my, 0.042), m_moss, scale=(1.25, 1.15, 0.45), subdiv=2, wobble=0.010, seed=510 + mi)

    # 5 cheerful four-leaf clover stems fanning outward at varied heights
    clovers = [
        (0.0, 0.0, 0.44, 0.128, (0.02, -0.02), 18.0, m_leaf_b),
        (-0.24, -0.16, 0.33, 0.108, (-0.08, -0.07), -12.0, m_leaf_a),
        (0.25, -0.14, 0.36, 0.112, (0.09, -0.06), 34.0, m_leaf_a),
        (-0.18, 0.22, 0.31, 0.102, (-0.07, 0.07), 56.0, m_leaf_b),
        (0.20, 0.20, 0.34, 0.106, (0.08, 0.06), -38.0, m_leaf_a),
    ]
    for ci, (cx, cy, ch, l_rad, (lx, ly), rot0, mat) in enumerate(clovers):
        pts = [
            (Vector((cx * 0.65, cy * 0.65, 0.03)), 0.026),
            (Vector((cx * 0.88 + lx * 0.45, cy * 0.88 + ly * 0.45, ch * 0.56)), 0.021),
            (Vector((cx + lx, cy + ly, ch)), 0.017),
        ]
        mc.add_tube(f"Stem_{ci}", pts, m_stem, segs=8)
        top = (cx + lx, cy + ly, ch)
        mc.add_sphere(f"Node_{ci}", 0.044, (top[0], top[1], top[2] + 0.008), mat, scale=(1.1, 1.1, 0.65), segs=9, rings=6)
        for k in range(4):
            ang = math.radians(rot0 + k * 90.0)
            _add_heart_leaflet(f"Leaf_{ci}_{k}", top, ang, math.radians(10.0 - (ci % 2) * 4.0), l_rad, mat)

    # 2 sparkling dewdrops resting on the hero clovers + 2 tiny butter-yellow clover buds
    mc.add_sphere("Dew_0", 0.032, (0.08, -0.05, 0.485), m_dew, scale=(1.0, 1.0, 0.86), segs=10, rings=7)
    mc.add_sphere("Dew_1", 0.026, (-0.30, -0.22, 0.372), m_dew, scale=(1.0, 1.0, 0.86), segs=10, rings=7)
    for bi, (bx, by, bh) in enumerate([(0.06, -0.28, 0.20), (-0.32, 0.05, 0.18)]):
        mc.add_tube(f"BudStem_{bi}", [(Vector((bx * 0.7, by * 0.7, 0.04)), 0.015), (Vector((bx, by, bh)), 0.012)], m_stem, segs=6)
        mc.add_sphere(f"Bud_{bi}", 0.040, (bx, by, bh + 0.02), m_bud, scale=(1.0, 1.0, 1.15), segs=9, rings=7)

    return mc.export_glb(
        "clover.glb",
        ground_to_zero=True,
        max_radius=0.68,
        max_tris=5200,
        preview_name="p5_clover.png",
        preview_yaw=20.0,
        preview_pitch=26.0,
    )


def build_daisy():
    mc.clean_scene_keep_mcp()
    m_moss = mc.make_mat("DaisyMoss", "#72AA52", roughness=0.84)
    m_stem = mc.make_mat("DaisyStem", "#5B9B49", roughness=0.78)
    m_leaf = mc.make_mat("DaisyLeaf", "#6FB456", roughness=0.74)
    m_petal_a = mc.make_mat("DaisyPetalA", "#FFFDF2", roughness=0.58)
    m_petal_b = mc.make_mat("DaisyPetalB", "#FFF4C8", roughness=0.60)
    m_center = mc.make_mat("DaisyCenter", "#F5B83D", roughness=0.62)

    mc.add_sphere("BaseMoss", 0.30, (0.0, 0.0, 0.045), m_moss, scale=(1.32, 1.24, 0.30), segs=15, rings=9, wobble=0.010, seed=521)

    spots = [
        (0.0, -0.02, 0.48, 1.18, (0.02, -0.05), 18),
        (-0.29, -0.18, 0.36, 0.96, (-0.06, -0.06), 24),
        (0.28, -0.15, 0.39, 1.02, (0.06, -0.05), 22),
        (-0.22, 0.24, 0.34, 0.90, (-0.04, 0.05), 14),
        (0.22, 0.22, 0.37, 0.94, (0.05, 0.04), 16),
    ]
    for i, (fx, fy, fh, sc, (lx, ly), tilt_x) in enumerate(spots):
        pts = [
            (Vector((fx * 0.68, fy * 0.68, 0.03)), 0.026 * sc),
            (Vector((fx * 0.90 + lx * 0.45, fy * 0.90 + ly * 0.45, fh * 0.54)), 0.021 * sc),
            (Vector((fx + lx, fy + ly, fh)), 0.017 * sc),
        ]
        mc.add_tube(f"Stem_{i}", pts, m_stem, segs=8)
        mc.add_sphere(f"LeafL_{i}", 0.095 * sc, (fx - 0.10 * sc, fy, fh * 0.34), m_leaf, scale=(1.42, 0.62, 0.28), rot=(0, -26, 22), segs=10, rings=7)
        mc.add_sphere(f"LeafR_{i}", 0.088 * sc, (fx + 0.10 * sc, fy + 0.03, fh * 0.30), m_leaf, scale=(1.32, 0.60, 0.28), rot=(0, 24, -26), segs=10, rings=7)

        hx, hy, hz = fx + lx, fy + ly, fh
        mc.add_sphere(f"Center_{i}", 0.078 * sc, (hx, hy, hz + 0.022), m_center, scale=(1.05, 1.05, 0.68), segs=12, rings=8)
        n_petals = 10
        p_mat = m_petal_a if i % 2 == 0 else m_petal_b
        for p in range(n_petals):
            a = (p / n_petals) * math.tau + i * 0.25
            px = hx + math.cos(a) * 0.118 * sc
            py = hy + math.sin(a) * 0.118 * sc
            pz = hz + 0.008 - math.sin(a) * 0.012 * (tilt_x / 20.0)
            mc.add_sphere(
                f"Petal_{i}_{p}",
                0.044 * sc,
                (px, py, pz),
                p_mat,
                scale=(1.78, 0.66, 0.32),
                rot=(0.0, -10.0, math.degrees(a)),
                segs=9,
                rings=6,
            )

    return mc.export_glb(
        "daisy.glb",
        ground_to_zero=True,
        max_radius=0.72,
        max_tris=6400,
        preview_name="p5_daisy.png",
        preview_yaw=18.0,
        preview_pitch=28.0,
    )


def build_willow():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("WillowBark", "#7C6047", roughness=0.90)
    m_bark_dk = mc.make_mat("WillowBarkDk", "#604935", roughness=0.92)
    m_moss = mc.make_mat("WillowMoss", "#6BA856", roughness=0.84)
    m_g_deep = mc.make_mat("WillowDeep", "#5B9A58", roughness=0.76)
    m_g_mid = mc.make_mat("WillowMid", "#7EC06D", roughness=0.72)
    m_g_lt = mc.make_mat("WillowLight", "#A5DC8C", roughness=0.68)

    # Gently leaning sculptural willow trunk
    trunk_pts = [
        (Vector((0.0, 0.02, 0.0)), 0.175),
        (Vector((-0.03, 0.01, 0.28)), 0.132),
        (Vector((-0.08, -0.02, 0.58)), 0.108),
        (Vector((-0.04, -0.01, 0.88)), 0.086),
        (Vector((0.04, 0.01, 1.12)), 0.062),
    ]
    mc.add_tube("Trunk", trunk_pts, m_bark, segs=13, twist_wobble=0.03, seed=531)

    for idx, (ang, r_len) in enumerate([(0.3, 0.34), (1.6, 0.31), (2.9, 0.36), (4.2, 0.30), (5.4, 0.32)]):
        ca, sa = math.cos(ang), math.sin(ang)
        mc.add_tube(
            f"Root_{idx}",
            [
                (Vector((ca * 0.08, sa * 0.08, 0.18)), 0.062),
                (Vector((ca * r_len * 0.55, sa * r_len * 0.55, 0.07)), 0.042),
                (Vector((ca * r_len, sa * r_len, 0.018)), 0.022),
            ],
            m_bark_dk,
            segs=9,
        )
    for mi, (mx, my, mr) in enumerate([(-0.18, -0.10, 0.11), (0.20, 0.08, 0.10), (-0.02, 0.22, 0.09)]):
        mc.add_ico(f"RootMoss_{mi}", mr, (mx, my, 0.042), m_moss, scale=(1.28, 1.12, 0.48), subdiv=2, wobble=0.012, seed=535 + mi)

    # 4 gracefully arching boughs reaching wide
    boughs = [
        [(-0.02, 0.0, 0.90, 0.056), (-0.28, -0.16, 1.16, 0.038), (-0.48, -0.22, 1.12, 0.022)],
        [(0.02, 0.0, 0.96, 0.054), (0.28, -0.14, 1.22, 0.036), (0.48, -0.18, 1.16, 0.022)],
        [(-0.02, 0.02, 0.98, 0.050), (-0.22, 0.24, 1.24, 0.034), (-0.40, 0.38, 1.18, 0.020)],
        [(0.02, 0.02, 1.00, 0.048), (0.24, 0.24, 1.26, 0.032), (0.42, 0.38, 1.20, 0.020)],
    ]
    for bi, pts in enumerate(boughs):
        mc.add_tube(f"Bough_{bi}", [(Vector((x, y, z)), r) for (x, y, z, r) in pts], m_bark, segs=9)

    # Soft billowing upper willow crown puffs (wider skirt to tuck vine roots cleanly inside!)
    crown_puffs = [
        ((0.0, 0.02, 1.40), 0.32, (1.28, 1.20, 0.72), m_g_lt),
        ((-0.26, -0.06, 1.27), 0.28, (1.20, 1.14, 0.70), m_g_mid),
        ((0.28, -0.04, 1.28), 0.28, (1.20, 1.14, 0.70), m_g_mid),
        ((-0.16, 0.22, 1.30), 0.26, (1.18, 1.14, 0.68), m_g_lt),
        ((0.18, 0.20, 1.30), 0.26, (1.18, 1.14, 0.68), m_g_mid),
        ((0.0, -0.24, 1.26), 0.26, (1.22, 1.10, 0.68), m_g_mid),
        ((-0.34, 0.14, 1.22), 0.22, (1.15, 1.10, 0.64), m_g_deep),
        ((0.36, 0.12, 1.23), 0.22, (1.15, 1.10, 0.64), m_g_deep),
    ]
    for pi, (pos, rad, scl, mat) in enumerate(crown_puffs):
        mc.add_sphere(f"Crown_{pi}", rad, pos, mat, scale=scl, segs=13, rings=9, wobble=0.018, seed=540 + pi)

    # Iconic cascading slender drooping willow curtain drapes tucked cleanly inside the crown!
    rng = random.Random(550)
    mats = [m_g_deep, m_g_mid, m_g_lt]
    for vi in range(22):
        a = (vi / 22.0) * math.tau + rng.uniform(-0.07, 0.07)
        rr = rng.uniform(0.30, 0.48)
        top_z = rng.uniform(1.22, 1.30)
        drop_len = rng.uniform(0.58, 0.90)
        sway_out = rng.uniform(0.05, 0.13)
        ca, sa = math.cos(a), math.sin(a)
        tang_x, tang_y = -sa, ca
        sw = rng.uniform(-0.05, 0.05)
        pts = [
            (Vector((ca * (rr * 0.72), sa * (rr * 0.72), top_z)), 0.022),
            (Vector((ca * (rr + sway_out * 0.55), sa * (rr + sway_out * 0.55), top_z - drop_len * 0.22)), 0.030),
            (Vector((ca * (rr + sway_out * 0.95) + tang_x * sw, sa * (rr + sway_out * 0.95) + tang_y * sw, top_z - drop_len * 0.54)), 0.027),
            (Vector((ca * (rr + sway_out * 1.05) - tang_x * sw * 0.6, sa * (rr + sway_out * 1.05) - tang_y * sw * 0.6, top_z - drop_len * 0.82)), 0.018),
            (Vector((ca * (rr + sway_out * 0.95), sa * (rr + sway_out * 0.95), top_z - drop_len)), 0.008),
        ]
        mc.add_tube(f"Vine_{vi}", pts, mats[vi % 3], segs=7, cap_start=True, cap_end=True)
        # Tiny leafy swell bead halfway down for soft stop-motion clay fullness
        mid_p = pts[2][0]
        mc.add_sphere(f"VineLeaf_{vi}", 0.036, mid_p, mats[(vi + 1) % 3], scale=(0.82, 0.82, 1.55), segs=7, rings=5)

    return mc.export_glb(
        "willow.glb",
        ground_to_zero=True,
        max_radius=0.78,
        max_tris=8200,
        preview_name="p5_willow.png",
        preview_yaw=20.0,
        preview_pitch=16.0,
    )


def build_lavender():
    mc.clean_scene_keep_mcp()
    m_moss = mc.make_mat("LavMoss", "#6C9F56", roughness=0.86)
    m_stem = mc.make_mat("LavStem", "#76A074", roughness=0.80)
    m_bud_dk = mc.make_mat("LavDark", "#7F5AD1", roughness=0.68)
    m_bud_md = mc.make_mat("LavMid", "#A880F0", roughness=0.64)
    m_bud_lt = mc.make_mat("LavLight", "#CFB6FF", roughness=0.60)

    mc.add_sphere("BaseMoss", 0.32, (0.0, 0.0, 0.055), m_moss, scale=(1.28, 1.22, 0.34), segs=15, rings=9, wobble=0.012, seed=561)

    # Fanning narrow silver-sage basal leaves
    for li in range(12):
        a = (li / 12.0) * math.tau + 0.12
        lx, ly = math.cos(a) * 0.16, math.sin(a) * 0.16
        mc.add_sphere(
            f"BasalLeaf_{li}",
            0.09,
            (lx, ly, 0.12),
            m_stem,
            scale=(1.95, 0.36, 0.24),
            rot=(0.0, -34.0, math.degrees(a)),
            segs=8,
            rings=6,
        )

    # 13 curved lavender spikes fanning gracefully with plump tiered flower whorls
    rng = random.Random(565)
    bud_mats = [m_bud_dk, m_bud_md, m_bud_lt]
    spike_specs = [(0.0, 0.0, 0.80, 0.02, -0.02)]
    for k in range(5):
        a = (k / 5.0) * math.tau + 0.2
        spike_specs.append((math.cos(a) * 0.13, math.sin(a) * 0.13, rng.uniform(0.64, 0.74), math.cos(a) * 0.11, math.sin(a) * 0.11))
    for k in range(7):
        a = (k / 7.0) * math.tau + 0.55
        spike_specs.append((math.cos(a) * 0.21, math.sin(a) * 0.21, rng.uniform(0.50, 0.62), math.cos(a) * 0.20, math.sin(a) * 0.20))

    for si, (bx, by, h, tx, ty) in enumerate(spike_specs):
        p0 = Vector((bx, by, 0.04))
        p1 = Vector((bx + tx * 0.45, by + ty * 0.45, h * 0.55))
        p2 = Vector((bx + tx, by + ty, h))
        mc.add_tube(f"SpikeStem_{si}", [(p0, 0.018), (p1, 0.015), (p2, 0.011)], m_stem, segs=7)

        # 6 plump overlapping stacked flower whorls crowning the upper 45% with zero gaps
        for wi in range(6):
            t = 0.54 + wi * 0.092
            wp = p0.lerp(p1, min(1.0, t / 0.55)) if t < 0.55 else p1.lerp(p2, (t - 0.55) / 0.45)
            r_bud = 0.056 - wi * 0.0055
            mc.add_sphere(
                f"Bud_{si}_{wi}",
                r_bud,
                wp,
                bud_mats[min(2, wi // 2)],
                scale=(1.08, 1.08, 1.34),
                segs=9,
                rings=6,
            )

    return mc.export_glb(
        "lavender.glb",
        ground_to_zero=True,
        max_radius=0.62,
        max_tris=6800,
        preview_name="p5_lavender.png",
        preview_yaw=20.0,
        preview_pitch=22.0,
    )


def build_maple_tree():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("MapleBark", "#6A4736", roughness=0.88)
    m_bark_dk = mc.make_mat("MapleBarkDk", "#4F3426", roughness=0.90)
    m_moss = mc.make_mat("MapleMoss", "#7FA048", roughness=0.84)
    m_red_dk = mc.make_mat("MapleRedDk", "#B93B2C", roughness=0.72)
    m_red = mc.make_mat("MapleRed", "#DC5C3E", roughness=0.68)
    m_orange = mc.make_mat("MapleOrange", "#EF8B45", roughness=0.64)
    m_gold = mc.make_mat("MapleGold", "#F5B84E", roughness=0.60)

    trunk_pts = [
        (Vector((0.0, 0.0, 0.0)), 0.165),
        (Vector((0.03, -0.02, 0.24)), 0.128),
        (Vector((0.06, 0.02, 0.52)), 0.104),
        (Vector((0.02, 0.03, 0.78)), 0.084),
        (Vector((-0.02, 0.01, 1.02)), 0.064),
    ]
    mc.add_tube("Trunk", trunk_pts, m_bark, segs=13, twist_wobble=0.03, seed=571)
    for idx, (ang, r_len) in enumerate([(0.15, 0.34), (1.4, 0.31), (2.7, 0.36), (4.0, 0.30), (5.2, 0.33)]):
        ca, sa = math.cos(ang), math.sin(ang)
        mc.add_tube(
            f"Root_{idx}",
            [
                (Vector((ca * 0.08, sa * 0.08, 0.18)), 0.065),
                (Vector((ca * r_len * 0.55, sa * r_len * 0.55, 0.075)), 0.044),
                (Vector((ca * r_len, sa * r_len, 0.018)), 0.022),
            ],
            m_bark_dk,
            segs=9,
        )
    for mi, (mx, my, mr) in enumerate([(-0.18, 0.14, 0.10), (0.20, -0.10, 0.095)]):
        mc.add_ico(f"RootMoss_{mi}", mr, (mx, my, 0.042), m_moss, scale=(1.25, 1.12, 0.50), subdiv=2, wobble=0.010, seed=574 + mi)

    boughs = [
        [(0.02, 0.02, 0.76, 0.060), (-0.28, -0.14, 1.02, 0.042), (-0.54, -0.20, 1.16, 0.022)],
        [(0.02, 0.02, 0.80, 0.058), (0.28, -0.12, 1.04, 0.040), (0.56, -0.16, 1.18, 0.022)],
        [(0.01, 0.03, 0.84, 0.054), (-0.20, 0.26, 1.12, 0.036), (-0.38, 0.44, 1.26, 0.020)],
        [(0.01, 0.02, 0.86, 0.052), (0.24, 0.24, 1.14, 0.036), (0.44, 0.40, 1.28, 0.020)],
        [(-0.01, 0.01, 0.96, 0.046), (0.02, -0.02, 1.26, 0.030), (0.02, 0.0, 1.48, 0.016)],
    ]
    for bi, pts in enumerate(boughs):
        mc.add_tube(f"Bough_{bi}", [(Vector((x, y, z)), r) for (x, y, z, r) in pts], m_bark, segs=9)

    # Tiered cloud puffs transitioning crimson bottom -> vermilion -> warm orange -> golden crown
    rng = random.Random(580)
    mats = [m_red_dk, m_red, m_orange, m_gold]
    clusters = [
        (Vector((-0.52, -0.18, 1.18)), 0.27),
        (Vector((0.54, -0.14, 1.20)), 0.28),
        (Vector((-0.34, 0.40, 1.26)), 0.27),
        (Vector((0.40, 0.36, 1.28)), 0.27),
        (Vector((0.0, -0.32, 1.22)), 0.26),
        (Vector((0.0, 0.02, 1.50)), 0.33),
        (Vector((-0.24, 0.0, 1.42)), 0.25),
        (Vector((0.26, 0.06, 1.42)), 0.26),
    ]
    idx = 0
    for c_pos, c_rad in clusters:
        mc.add_sphere(f"MapleCore_{idx}", c_rad * 0.74, c_pos, m_red, scale=(1.22, 1.12, 0.66), segs=13, rings=8, wobble=0.022, seed=580 + idx)
        idx += 1
        for k in range(5):
            a = (k / 5.0) * math.tau + rng.uniform(-0.22, 0.22)
            elev = rng.uniform(-0.07, 0.14)
            p_pos = c_pos + Vector((math.cos(a) * c_rad * 0.70, math.sin(a) * c_rad * 0.70, elev))
            r_sub = c_rad * rng.uniform(0.38, 0.54)
            hn = max(0.0, min(1.0, (p_pos.z - 1.06) / 0.54))
            mat = mats[0] if hn < 0.26 else (mats[1] if hn < 0.56 else (mats[2] if hn < 0.82 else mats[3]))
            mc.add_sphere(
                f"MaplePuff_{idx}",
                r_sub,
                p_pos,
                mat,
                scale=(rng.uniform(1.02, 1.32), rng.uniform(0.95, 1.20), rng.uniform(0.56, 0.74)),
                segs=11,
                rings=7,
                wobble=0.015,
                seed=600 + idx,
            )
            idx += 1

    # Fallen & floating autumn maple leaves around the trunk
    leaf_spots = [
        (-0.34, -0.26, 0.78, (18, 22, 35), m_orange),
        (0.38, -0.20, 0.68, (-20, 26, 15), m_red),
        (0.18, -0.34, 0.44, (12, -16, 70), m_gold),
        (-0.28, -0.26, 0.032, (2, 4, 24), m_red),
        (0.24, -0.22, 0.030, (-3, 5, 88), m_orange),
        (0.12, 0.28, 0.030, (4, -3, 142), m_gold),
    ]
    for li, (lx, ly, lz, rot, mat) in enumerate(leaf_spots):
        mc.add_sphere(f"FallLeaf_{li}", 0.042, (lx, ly, lz), mat, scale=(1.35, 0.95, 0.20), rot=rot, segs=8, rings=5)

    return mc.export_glb(
        "maple_tree.glb",
        ground_to_zero=True,
        max_radius=0.86,
        max_tris=8800,
        preview_name="p5_maple_tree.png",
        preview_yaw=20.0,
        preview_pitch=16.0,
    )


def build_lily_bell():
    mc.clean_scene_keep_mcp()
    m_moss = mc.make_mat("LilyMoss", "#5D9B56", roughness=0.84)
    m_leaf_a = mc.make_mat("LilyLeafA", "#4F9A5D", roughness=0.72)
    m_leaf_b = mc.make_mat("LilyLeafB", "#6BB46F", roughness=0.70)
    m_stem = mc.make_mat("LilyStem", "#5EA866", roughness=0.74)
    m_bell = mc.make_mat("LilyBellGlow", "#6CDDF0", roughness=0.28, coat=0.50, emission_hex="#5AD6EC", emission_strength=0.85)
    m_core = mc.make_mat("LilyStamen", "#FFD64C", roughness=0.22, emission_hex="#FFCE3E", emission_strength=1.35)
    m_mote = mc.make_mat("LilyMote", "#88ECFF", roughness=0.16, emission_hex="#74E4FF", emission_strength=1.45)

    mc.add_sphere("BaseMoss", 0.28, (0.0, 0.0, 0.048), m_moss, scale=(1.26, 1.18, 0.34), segs=14, rings=9, wobble=0.010, seed=621)

    # Broad arching cupped lily-of-the-valley leaves tapering gracefully to curved tips
    leaf_specs = [
        (0.0, 0.05, 18.0, 0.62, m_leaf_a),
        (-0.12, 0.02, 148.0, 0.56, m_leaf_b),
        (0.14, 0.0, -32.0, 0.52, m_leaf_b),
        (0.06, 0.14, 92.0, 0.54, m_leaf_a),
        (-0.10, -0.10, -135.0, 0.44, m_leaf_a),
    ]
    for li, (ox, oy, yaw_d, h, mat) in enumerate(leaf_specs):
        a = math.radians(yaw_d)
        ca, sa = math.cos(a), math.sin(a)
        pts = [
            (Vector((ox, oy, 0.04)), 0.036),
            (Vector((ox + ca * 0.06, oy + sa * 0.06, h * 0.36)), 0.074),
            (Vector((ox + ca * 0.14, oy + sa * 0.14, h * 0.68)), 0.062),
            (Vector((ox + ca * 0.24, oy + sa * 0.24, h * 0.90)), 0.032),
            (Vector((ox + ca * 0.33, oy + sa * 0.33, h * 0.98)), 0.008),
        ]
        obj = mc.add_tube(f"ArchLeaf_{li}", pts, mat, segs=9)
        for v in obj.data.vertices:
            local_dx = v.co.x - (ox + ca * 0.10)
            local_dy = v.co.y - (oy + sa * 0.10)
            par = ca * local_dx + sa * local_dy
            v.co.x -= ca * par * 0.52
            v.co.y -= sa * par * 0.52
        obj.data.update()

    # 3 smooth bezier-curved arching stalks lined with glowing nodding bell flowers
    bell_prof = [
        (0.088, 0.0),
        (0.072, 0.032),
        (0.064, 0.078),
        (0.042, 0.118),
        (0.012, 0.136),
    ]
    stalk_specs = [
        (0.0, -0.02, 0.72, -0.22, -0.18, 4),
        (-0.14, 0.04, 0.62, -0.32, 0.02, 3),
        (0.14, 0.02, 0.66, 0.30, -0.08, 3),
    ]
    for si, (ox, oy, h, ex, ey, n_bells) in enumerate(stalk_specs):
        c0 = Vector((ox, oy, 0.05))
        c1 = Vector((ox + ex * 0.10, oy + ey * 0.10, h * 0.96))
        c2 = Vector((ox + ex * 0.72, oy + ey * 0.72, h * 1.08))
        c3 = Vector((ox + ex * 1.18, oy + ey * 1.18, h - 0.10))
        curve_pts = []
        for s in range(9):
            t = s / 8.0
            mt = 1.0 - t
            bp = mt**3 * c0 + 3 * mt**2 * t * c1 + 3 * mt * t**2 * c2 + t**3 * c3
            curve_pts.append((bp, 0.018 - 0.008 * t))
        mc.add_tube(f"Stalk_{si}", curve_pts, m_stem, segs=7)

        for bi in range(n_bells):
            t = 0.42 + (bi / max(1, n_bells - 1)) * 0.56
            mt = 1.0 - t
            bp = mt**3 * c0 + 3 * mt**2 * t * c1 + 3 * mt * t**2 * c2 + t**3 * c3
            bell_top = (bp.x, bp.y - 0.022, bp.z - 0.138)
            mc.add_lathe(f"Emissive_Bell_{si}_{bi}", bell_prof, bell_top, m_bell, segs=12, lobe_count=6, lobe_amp=0.10, cap_bottom=False, cap_top=True)
            mc.add_sphere(f"Emissive_Core_{si}_{bi}", 0.026, (bp.x, bp.y - 0.022, bp.z - 0.130), m_core, segs=8, rings=6)

    for mi, (mx, my, mz) in enumerate([(-0.26, -0.18, 0.78), (0.28, -0.12, 0.84), (0.04, 0.14, 0.90)]):
        mc.add_sphere(f"Emissive_Mote_{mi}", 0.028, (mx, my, mz), m_mote, segs=8, rings=6)

    return mc.export_glb(
        "lily_bell.glb",
        ground_to_zero=True,
        max_radius=0.66,
        max_tris=6400,
        preview_name="p5_lily_bell.png",
        preview_yaw=16.0,
        preview_pitch=16.0,
    )


def build_golden_ginkgo():
    mc.clean_scene_keep_mcp()
    m_bark = mc.make_mat("GinkgoBark", "#7C5B3E", roughness=0.88)
    m_bark_dk = mc.make_mat("GinkgoBarkDk", "#5C422B", roughness=0.90)
    m_moss = mc.make_mat("GinkgoMoss", "#78A84C", roughness=0.84)
    m_gold_dk = mc.make_mat("GinkgoGoldDk", "#D49524", roughness=0.70)
    m_gold_md = mc.make_mat("GinkgoGoldMd", "#F4BF3E", roughness=0.64)
    m_gold_lt = mc.make_mat("GinkgoGoldLt", "#FFE066", roughness=0.58)
    m_glow = mc.make_mat("GinkgoGlow", "#FFF3A2", roughness=0.22, emission_hex="#FFD95E", emission_strength=1.65)
    m_stone = mc.make_mat("GinkgoRope", "#E8C66E", roughness=0.82)

    # Majestic gently curved sacred trunk with flared gnarled roots
    trunk_pts = [
        (Vector((0.0, 0.0, 0.0)), 0.205),
        (Vector((0.02, -0.02, 0.26)), 0.155),
        (Vector((0.05, 0.02, 0.56)), 0.125),
        (Vector((0.02, 0.02, 0.86)), 0.100),
        (Vector((-0.02, 0.0, 1.12)), 0.072),
    ]
    mc.add_tube("Trunk", trunk_pts, m_bark, segs=14, twist_wobble=0.032, seed=641)
    for idx, (ang, r_len) in enumerate([(0.1, 0.40), (1.35, 0.36), (2.6, 0.42), (3.85, 0.35), (5.1, 0.38)]):
        ca, sa = math.cos(ang), math.sin(ang)
        mc.add_tube(
            f"Root_{idx}",
            [
                (Vector((ca * 0.10, sa * 0.10, 0.22)), 0.078),
                (Vector((ca * r_len * 0.55, sa * r_len * 0.55, 0.085)), 0.052),
                (Vector((ca * r_len, sa * r_len, 0.02)), 0.026),
            ],
            m_bark_dk,
            segs=10,
        )

    # Moss cushions + subtle sacred stone lantern base pair at the roots
    for mi, (mx, my, mr) in enumerate([(-0.22, 0.16, 0.12), (0.24, -0.10, 0.11), (-0.06, -0.24, 0.10)]):
        mc.add_ico(f"RootMoss_{mi}", mr, (mx, my, 0.046), m_moss, scale=(1.28, 1.14, 0.48), subdiv=2, wobble=0.012, seed=644 + mi)
    mc.add_cyl("ShrineRope", 0.158, 0.162, 0.048, (0.02, 0.0, 0.34), m_stone, segs=16, bevel_w=0.012, bevel_segs=2)

    boughs = [
        [(0.02, 0.01, 0.84, 0.068), (-0.30, -0.14, 1.12, 0.046), (-0.60, -0.20, 1.28, 0.024)],
        [(0.02, 0.01, 0.88, 0.066), (0.32, -0.12, 1.16, 0.044), (0.62, -0.16, 1.30, 0.024)],
        [(0.01, 0.02, 0.92, 0.060), (-0.22, 0.28, 1.22, 0.040), (-0.42, 0.46, 1.36, 0.022)],
        [(0.01, 0.02, 0.94, 0.058), (0.26, 0.26, 1.24, 0.040), (0.48, 0.44, 1.38, 0.022)],
        [(-0.01, 0.0, 1.06, 0.052), (0.0, -0.02, 1.38, 0.036), (0.0, 0.0, 1.62, 0.020)],
    ]
    for bi, pts in enumerate(boughs):
        mc.add_tube(f"Bough_{bi}", [(Vector((x, y, z)), r) for (x, y, z, r) in pts], m_bark, segs=10)

    # Grand glowing golden cloud canopy (rich fan-crown silhouette!)
    rng = random.Random(650)
    mats = [m_gold_dk, m_gold_md, m_gold_lt]
    clusters = [
        (Vector((-0.56, -0.18, 1.30)), 0.30),
        (Vector((0.58, -0.14, 1.32)), 0.31),
        (Vector((-0.36, 0.42, 1.36)), 0.29),
        (Vector((0.44, 0.38, 1.38)), 0.30),
        (Vector((0.0, -0.34, 1.34)), 0.28),
        (Vector((0.0, 0.02, 1.62)), 0.36),
        (Vector((-0.28, 0.0, 1.54)), 0.27),
        (Vector((0.28, 0.06, 1.55)), 0.28),
    ]
    idx = 0
    for c_pos, c_rad in clusters:
        mc.add_sphere(f"GinkgoCore_{idx}", c_rad * 0.74, c_pos, m_gold_md, scale=(1.18, 1.10, 0.70), segs=13, rings=8, wobble=0.022, seed=650 + idx)
        idx += 1
        for k in range(5):
            a = (k / 5.0) * math.tau + rng.uniform(-0.22, 0.22)
            elev = rng.uniform(-0.06, 0.16)
            p_pos = c_pos + Vector((math.cos(a) * c_rad * 0.70, math.sin(a) * c_rad * 0.70, elev))
            r_sub = c_rad * rng.uniform(0.38, 0.54)
            hn = max(0.0, min(1.0, (p_pos.z - 1.14) / 0.58))
            mat = mats[0] if hn < 0.32 else (mats[1] if hn < 0.68 else mats[2])
            mc.add_sphere(
                f"GinkgoPuff_{idx}",
                r_sub,
                p_pos,
                mat,
                scale=(rng.uniform(1.02, 1.28), rng.uniform(0.95, 1.18), rng.uniform(0.62, 0.80)),
                segs=11,
                rings=7,
                wobble=0.014,
                seed=680 + idx,
            )
            idx += 1

    # Sacred glowing golden leaf stars & floating fan leaves
    glow_spots = [
        (-0.32, -0.32, 0.90),
        (0.36, -0.24, 0.82),
        (-0.14, -0.40, 0.58),
        (0.24, -0.32, 0.48),
        (-0.44, 0.12, 0.76),
        (0.46, 0.14, 1.02),
        (0.0, -0.38, 1.18),
    ]
    for gi, (gx, gy, gz) in enumerate(glow_spots):
        mc.add_sphere(f"Emissive_GoldLeaf_{gi}", 0.044, (gx, gy, gz), m_glow, scale=(1.35, 1.05, 0.28), rot=(18 * (gi % 3), -16, gi * 42), segs=9, rings=6)

    for fi, (fx, fy, rz) in enumerate([(-0.30, -0.28, 20), (0.30, -0.26, 75), (-0.10, 0.34, 130), (0.22, 0.30, -35)]):
        mc.add_sphere(f"GroundLeaf_{fi}", 0.046, (fx, fy, 0.028), m_gold_lt, scale=(1.32, 0.98, 0.20), rot=(0, 0, rz), segs=8, rings=5)

    return mc.export_glb(
        "golden_ginkgo.glb",
        ground_to_zero=True,
        max_radius=0.90,
        max_tris=9200,
        preview_name="p5_golden_ginkgo.png",
        preview_yaw=20.0,
        preview_pitch=16.0,
    )


def run_batch5():
    res = []
    for fn in (
        build_clover,
        build_daisy,
        build_willow,
        build_lavender,
        build_maple_tree,
        build_lily_bell,
        build_golden_ginkgo,
    ):
        res.append(fn())
    mc.clean_scene_keep_mcp()
    return res

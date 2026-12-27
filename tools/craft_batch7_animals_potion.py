"""
Batch 7 — 7 Missing Animals + 1 Magic Potion sculpted in live Blender 5.2 MCP:
  - snail.glb          (迷路小蜗牛 — cream snail + spiral cinnamon shell on moss leaf)
  - ladybug.glb        (胖嘟嘟瓢虫 — plump glossy red ladybug with 7 spots on emerald leaf)
  - sparrow.glb        (白绒小麻雀 — fluffy mochi-ball cream & oat sparrow on twig perch)
  - squirrel.glb       (松果小松鼠 — russet squirrel hugging layered pine cone + giant fluffy tail)
  - blue_butterfly.glb (蓝翼幻蝶 — luminous morpho-blue butterfly hovering over tiny blossom)
  - hedgehog.glb       (背果小刺猬 — cozy hedgehog with rounded clay quills & 2 back berries)
  - aurora_deer.glb    (极光小灵鹿 — celestial pastel fawn with glowing flower antlers)
  - growth_potion.glb  (魔法催熟露 — corked glass flask glowing with mint-emerald elixir)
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


def build_snail():
    mc.clean_scene_keep_mcp()
    m_leaf = mc.make_mat("SnailLeaf", "#71AE56", roughness=0.72)
    m_body = mc.make_mat("SnailBody", "#F2DFC6", roughness=0.74)
    m_shell = mc.make_mat("SnailShell", "#C98D5A", roughness=0.68)
    m_stripe = mc.make_mat("SnailStripe", "#8F5934", roughness=0.74)
    m_rim = mc.make_mat("SnailRim", "#E5C19B", roughness=0.72)
    m_eye = mc.make_mat("SnailEye", "#261A14", roughness=0.08, coat=0.85)
    m_blush = mc.make_mat("SnailBlush", "#F4A3A8", roughness=0.76)

    # Soft curved mossy leaf coaster base
    mc.add_sphere("LeafBase", 0.34, (0.0, 0.02, 0.036), m_leaf, scale=(1.15, 1.38, 0.20), segs=16, rings=9)

    # Plump gliding cream snail body facing -Y
    mc.add_sphere("Body", 0.16, (0.0, -0.02, 0.13), m_body, scale=(0.82, 1.85, 0.62), segs=18, rings=12)
    mc.add_sphere("TailTip", 0.09, (0.0, 0.28, 0.09), m_body, scale=(0.76, 1.35, 0.50), segs=12, rings=8)
    # Cute rounded head lifted gently forward (-Y)
    hx, hy, hz = 0.0, -0.27, 0.21
    mc.add_sphere("Head", 0.125, (hx, hy, hz), m_body, scale=(0.96, 1.05, 0.94), segs=16, rings=12)

    # Perky upturned eyestalk tentacles with glossy bead eyes + cheeks + smile
    for side in (-1, 1):
        p0 = Vector((side * 0.055, hy - 0.04, hz + 0.08))
        p1 = Vector((side * 0.095, hy - 0.09, hz + 0.22))
        mc.add_tube(f"Stalk_{side}", [(p0, 0.022), (p1, 0.018)], m_body, segs=8)
        mc.add_sphere(f"Eye_{side}", 0.038, p1, m_eye, segs=10, rings=8)
        mc.add_sphere(f"Blush_{side}", 0.028, (side * 0.095, hy - 0.09, hz - 0.01), m_blush, scale=(1.1, 0.5, 0.72), segs=8, rings=6)
    mc.add_tube(
        "Mouth",
        [(Vector((-0.028, hy - 0.118, hz - 0.032)), 0.008), (Vector((0.0, hy - 0.124, hz - 0.040)), 0.009), (Vector((0.028, hy - 0.118, hz - 0.032)), 0.008)],
        m_eye,
        segs=6,
    )

    # Big iconic coiled spiral shell perched cleanly on back (smooth flush swirl — zero floating rings!)
    shell_pts = []
    n_pts = 24
    for i in range(n_pts):
        t = i / (n_pts - 1)
        ang = t * math.tau * 1.85
        r_coil = 0.022 + t * 0.175
        sy = 0.06 + math.cos(ang) * r_coil
        sz = 0.34 + math.sin(ang) * r_coil
        rad = 0.036 + t * 0.128
        sx = (1.0 - t) * 0.032
        shell_pts.append((Vector((sx, sy, sz)), rad))
    mc.add_tube("SpiralShell", shell_pts, m_shell, segs=14, cap_start=True, cap_end=True)
    # Smooth flush sculpted cheek bosses & subtle spiral stripes snugly seated into the shell flanks
    for side in (-1, 1):
        mc.add_sphere(f"ShellCheek_{side}", 0.155, (side * 0.098, 0.06, 0.34), m_shell, scale=(0.48, 1.04, 1.04), segs=14, rings=9)
        mc.add_sphere(f"ShellStripe_{side}", 0.118, (side * 0.145, 0.06, 0.34), m_stripe, scale=(0.30, 1.0, 1.0), segs=12, rings=8)
        mc.add_sphere(f"ShellSwirl_{side}", 0.068, (side * 0.165, 0.06, 0.34), m_rim, scale=(0.28, 1.0, 1.0), segs=10, rings=7)
        mc.add_sphere(f"ShellCore_{side}", 0.030, (side * 0.178, 0.06, 0.34), m_stripe, scale=(0.35, 1.0, 1.0), segs=8, rings=6)

    return mc.export_glb(
        "snail.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=5200,
        preview_name="p7_snail.png",
        preview_yaw=32.0,
        preview_pitch=16.0,
    )


def build_ladybug():
    mc.clean_scene_keep_mcp()
    m_leaf = mc.make_mat("BugLeaf", "#5FA84E", roughness=0.68, coat=0.18)
    m_vein = mc.make_mat("BugVein", "#7CC664", roughness=0.72)
    m_shell = mc.make_mat("BugRed", "#E44242", roughness=0.22, coat=0.75)
    m_dark = mc.make_mat("BugDark", "#2E2626", roughness=0.38, coat=0.30)
    m_white = mc.make_mat("BugWhite", "#FFFBF0", roughness=0.40)
    m_blush = mc.make_mat("BugBlush", "#F7A2A8", roughness=0.72)

    # Plump curved emerald leaf cushion
    mc.add_sphere("LeafPad", 0.38, (0.0, 0.0, 0.042), m_leaf, scale=(1.12, 1.42, 0.22), rot=(0, 0, 16), segs=18, rings=10)
    mc.add_tube("LeafVein", [(Vector((-0.08, -0.36, 0.088)), 0.015), (Vector((0.0, 0.0, 0.118)), 0.018), (Vector((0.10, 0.38, 0.082)), 0.012)], m_vein, segs=7)

    # Super plump domed glossy coral-red ladybug shell (clean polycount so spots stay silky smooth!)
    mc.add_sphere("BodyBase", 0.26, (0.0, 0.04, 0.155), m_dark, scale=(1.00, 1.12, 0.50), segs=16, rings=10)
    mc.add_sphere("RedShell", 0.275, (0.0, 0.04, 0.205), m_shell, scale=(1.05, 1.16, 0.85), segs=20, rings=14)
    # Clean dark wing seam line hugging the red shell cleanly
    mc.add_tube(
        "WingSeam",
        [(Vector((0.0, -0.17, 0.390)), 0.013), (Vector((0.0, 0.04, 0.442)), 0.014), (Vector((0.0, 0.26, 0.375)), 0.013), (Vector((0.0, 0.345, 0.23)), 0.011)],
        m_dark,
        segs=6,
    )
    # 7 smooth flush sculpted black polka dots aligned tangentially to the red shell dome
    dots = [
        (-0.145, -0.05, 0.378, 0.062, (-12, -26, 0)),
        (0.145, -0.05, 0.378, 0.062, (-12, 26, 0)),
        (-0.195, 0.14, 0.332, 0.064, (14, -38, 0)),
        (0.195, 0.14, 0.332, 0.064, (14, 38, 0)),
        (-0.095, 0.26, 0.312, 0.052, (34, -18, 0)),
        (0.095, 0.26, 0.312, 0.052, (34, 18, 0)),
        (0.0, 0.05, 0.425, 0.050, (0, 0, 0)),
    ]
    for di, (dx, dy, dz, dr, drot) in enumerate(dots):
        mc.add_sphere(f"Spot_{di}", dr, (dx, dy, dz), m_dark, scale=(1.0, 1.0, 0.30), rot=drot, segs=10, rings=6)

    # Adorable round head facing -Y + crisp forward-facing glossy eyes + blush + tiny antennae
    hx, hy, hz = 0.0, -0.255, 0.205
    mc.add_sphere("Head", 0.162, (hx, hy, hz), m_dark, scale=(1.10, 0.96, 0.90), segs=16, rings=11)
    for side in (-1, 1):
        mc.add_sphere(f"EyeRing_{side}", 0.044, (side * 0.072, hy - 0.132, hz + 0.032), m_white, scale=(1.0, 0.72, 1.05), segs=10, rings=7)
        mc.add_sphere(f"Pupil_{side}", 0.026, (side * 0.074, hy - 0.158, hz + 0.034), m_dark, scale=(1.0, 0.75, 1.0), segs=8, rings=6)
        mc.add_sphere(f"Blush_{side}", 0.032, (side * 0.118, hy - 0.115, hz - 0.030), m_blush, scale=(1.1, 0.5, 0.72), segs=8, rings=5)
        mc.add_tube(
            f"Antenna_{side}",
            [(Vector((side * 0.052, hy - 0.05, hz + 0.115)), 0.014), (Vector((side * 0.112, hy - 0.15, hz + 0.215)), 0.011)],
            m_dark,
            segs=6,
        )
        mc.add_sphere(f"AntTip_{side}", 0.022, (side * 0.112, hy - 0.15, hz + 0.215), m_dark, segs=8, rings=5)

    # 6 stubby cute clay legs tucked cleanly beneath the dark belly (zero shell clipping!)
    for side in (-1, 1):
        for ly in (-0.10, 0.06, 0.22):
            mc.add_tube(
                f"Leg_{side}_{ly:+.2f}",
                [(Vector((side * 0.19, ly, 0.115)), 0.022), (Vector((side * 0.285, ly - 0.015, 0.072)), 0.019)],
                m_dark,
                segs=6,
            )

    return mc.export_glb(
        "ladybug.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=4600,
        preview_name="p7_ladybug.png",
        preview_yaw=22.0,
        preview_pitch=24.0,
    )


def build_sparrow():
    mc.clean_scene_keep_mcp()
    m_cream = mc.make_mat("SparrowCream", "#FFF8EC", roughness=0.80)
    m_oat = mc.make_mat("SparrowOat", "#CFAF89", roughness=0.82)
    m_wing_dk = mc.make_mat("SparrowWingDk", "#9E7A56", roughness=0.84)
    m_beak = mc.make_mat("SparrowBeak", "#E9A94B", roughness=0.45)
    m_eye = mc.make_mat("SparrowEye", "#201916", roughness=0.08, coat=0.85)
    m_blush = mc.make_mat("SparrowBlush", "#F7A6A8", roughness=0.76)
    m_twig = mc.make_mat("SparrowTwig", "#7D583A", roughness=0.88)
    m_moss = mc.make_mat("SparrowMoss", "#70AC56", roughness=0.84)

    # Cozy mossy pebble & short rustic twig perch base
    mc.add_sphere("PerchMoss", 0.26, (0.0, 0.02, 0.045), m_moss, scale=(1.22, 1.08, 0.32), segs=14, rings=9)
    mc.add_tube(
        "PerchTwig",
        [(Vector((-0.34, -0.02, 0.10)), 0.036), (Vector((0.0, 0.0, 0.115)), 0.042), (Vector((0.36, 0.04, 0.105)), 0.030)],
        m_twig,
        segs=9,
    )

    # Adorable fluffy mochi-ball round sparrow standing proudly on visible cute orange feet!
    m_shine = mc.make_mat("SparrowShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.4)
    mc.add_sphere("Body", 0.245, (0.0, 0.02, 0.375), m_cream, scale=(1.04, 1.08, 0.96), segs=20, rings=14, wobble=0.004, seed=821)
    # Soft toasted-oat cap resting cleanly on upper crown/back (zero forehead clip!)
    mc.add_sphere("CrownCap", 0.205, (0.0, 0.072, 0.492), m_oat, scale=(1.02, 1.04, 0.70), segs=16, rings=11)

    # Cute tucked plump wings seated snugly into shoulders so flapping stays seamless
    for side in (-1, 1):
        mc.add_sphere(
            f"Wing_{side}",
            0.145,
            (side * 0.205, 0.04, 0.365),
            m_oat,
            scale=(0.56, 1.24, 0.84),
            rot=(10, side * -10, side * 12),
            segs=13,
            rings=9,
        )
        mc.add_sphere(
            f"WingTip_{side}",
            0.092,
            (side * 0.200, 0.14, 0.330),
            m_wing_dk,
            scale=(0.50, 1.15, 0.62),
            rot=(16, 0, side * 18),
            segs=10,
            rings=7,
        )

    # Pert little upturned tail feathers at back (+Y)
    for ti, (tx, rz) in enumerate([(-0.045, -14), (0.0, 0), (0.045, 14)]):
        mc.add_sphere(f"Tail_{ti}", 0.075, (tx, 0.275, 0.365), m_wing_dk, scale=(0.68, 1.92, 0.36), rot=(-28, 0, rz), segs=10, rings=6)

    # Tiny triangular ochre beak, big glossy bead eyes + sparkle shine, rosy cheeks facing -Y
    mc.add_cyl("Beak", 0.056, 0.012, 0.090, (0.0, -0.255, 0.405), m_beak, segs=10, rot=(-94, 0, 0), bevel_w=0.008, bevel_segs=1)
    for side in (-1, 1):
        mc.add_sphere(f"Eye_{side}", 0.038, (side * 0.102, -0.212, 0.448), m_eye, segs=10, rings=7)
        mc.add_sphere(f"Emissive_EyeShine_{side}", 0.012, (side * 0.102 + 0.012, -0.244, 0.460), m_shine, segs=6, rings=5)
        mc.add_sphere(f"Blush_{side}", 0.042, (side * 0.142, -0.188, 0.388), m_blush, scale=(1.15, 0.50, 0.72), segs=8, rings=6)
        # Clearly visible cute orange bird legs + splayed 3-toe feet grounded below the plump body!
        mc.add_cyl(f"Leg_{side}", 0.018, 0.022, 0.125, (side * 0.082, 0.00, 0.140), m_beak, segs=8, bevel_w=0.004, bevel_segs=1)
        mc.add_sphere(f"Foot_{side}", 0.042, (side * 0.082, -0.045, 0.078), m_beak, scale=(0.95, 1.55, 0.42), segs=9, rings=6)
        for toe_dx, toe_ang in ((-0.026, 22), (0.026, -22)):
            mc.add_sphere(f"FootToe_{side}_{toe_ang}", 0.022, (side * 0.082 + toe_dx, -0.092, 0.072), m_beak, scale=(0.65, 1.65, 0.48), rot=(0, 0, toe_ang), segs=7, rings=5)

    return mc.export_glb(
        "sparrow.glb",
        ground_to_zero=True,
        max_radius=0.46,
        max_tris=4600,
        preview_name="p7_sparrow.png",
        preview_yaw=22.0,
        preview_pitch=16.0,
    )


def build_squirrel():
    mc.clean_scene_keep_mcp()
    m_fur = mc.make_mat("SqFur", "#C57130", roughness=0.80)
    m_fur_dk = mc.make_mat("SqFurDk", "#944E1E", roughness=0.82)
    m_cream = mc.make_mat("SqCream", "#FCEBD2", roughness=0.80)
    m_cone = mc.make_mat("SqPineCone", "#8A5634", roughness=0.86)
    m_cone_lt = mc.make_mat("SqConeTip", "#B07549", roughness=0.84)
    m_eye = mc.make_mat("SqEye", "#231710", roughness=0.08, coat=0.85)
    m_blush = mc.make_mat("SqBlush", "#F7A2A0", roughness=0.76)

    # Upright plump sitting russet squirrel body
    mc.add_sphere("Torso", 0.21, (0.0, 0.04, 0.23), m_fur, scale=(0.98, 1.04, 1.18), segs=18, rings=14)
    mc.add_sphere("Belly", 0.155, (0.0, -0.10, 0.22), m_cream, scale=(0.92, 0.72, 1.08), segs=14, rings=10)
    for side in (-1, 1):
        mc.add_sphere(f"Foot_{side}", 0.082, (side * 0.12, -0.10, 0.056), m_fur, scale=(0.92, 1.38, 0.60), segs=12, rings=8)

    # Big cute round head facing -Y + tufted ears + rosy cheeks + glossy eyes
    hx, hy, hz = 0.0, -0.02, 0.50
    mc.add_sphere("Head", 0.195, (hx, hy, hz), m_fur, scale=(1.10, 1.04, 0.96), segs=20, rings=14)
    mc.add_sphere("Muzzle", 0.088, (0.0, hy - 0.16, hz - 0.045), m_cream, scale=(1.22, 0.76, 0.78), segs=12, rings=9)
    mc.add_sphere("Nose", 0.028, (0.0, hy - 0.222, hz - 0.015), m_eye, scale=(1.2, 0.85, 0.9), segs=9, rings=7)

    for side in (-1, 1):
        mc.add_sphere(f"Ear_{side}", 0.072, (side * 0.142, hy + 0.02, hz + 0.165), m_fur, scale=(0.68, 0.88, 1.25), rot=(0, side * 14, 0), segs=12, rings=9)
        mc.add_sphere(f"EarIn_{side}", 0.044, (side * 0.140, hy - 0.036, hz + 0.160), m_cream, scale=(0.56, 0.44, 1.04), rot=(0, side * 14, 0), segs=9, rings=7)
        mc.add_sphere(f"Eye_{side}", 0.036, (side * 0.095, hy - 0.168, hz + 0.030), m_eye, segs=10, rings=8)
        mc.add_sphere(f"Blush_{side}", 0.040, (side * 0.145, hy - 0.145, hz - 0.040), m_blush, scale=(1.15, 0.45, 0.72), segs=8, rings=6)

    # Big chunky layered pinecone hugged tightly in front paws (clean low-poly scales so tail NEVER gets decimated!)
    cx, cy, cz = 0.0, -0.22, 0.24
    mc.add_sphere("ConeCore", 0.102, (cx, cy, cz), m_cone, scale=(0.95, 0.95, 1.30), segs=10, rings=7)
    for row, (dz, r_ring, n_sc) in enumerate([(-0.068, 0.068, 4), (-0.006, 0.086, 5), (0.056, 0.070, 4)]):
        for k in range(n_sc):
            a = (k / n_sc) * math.tau + row * 0.65
            mc.add_sphere(
                f"ConeScale_{row}_{k}",
                0.044,
                (cx + math.cos(a) * r_ring, cy + math.sin(a) * r_ring, cz + dz),
                m_cone_lt if row % 2 == 0 else m_cone,
                scale=(1.0, 0.68, 0.90),
                rot=(24, 0, math.degrees(a) + 90),
                segs=6,
                rings=5,
            )
    for side in (-1, 1):
        mc.add_sphere(f"Paw_{side}", 0.062, (side * 0.115, -0.21, 0.27), m_fur, scale=(0.95, 1.25, 0.78), rot=(0, 0, side * -28), segs=9, rings=6)

    # Iconic lush ROUND velvety S-curved fluffy squirrel tail (built from plump smooth overlapping clay puffs — zero jagged shark-fin polygons!)
    tail_puffs = [
        ("FluffyTail_0", 0.110, (0.0, 0.21, 0.18), m_fur, (0.95, 1.05, 1.05)),
        ("FluffyTail_1", 0.145, (0.0, 0.31, 0.30), m_fur, (1.00, 1.12, 1.15)),
        ("FluffyTail_2", 0.172, (0.0, 0.36, 0.46), m_fur, (1.02, 1.08, 1.20)),
        ("FluffyTail_3", 0.176, (0.0, 0.31, 0.63), m_fur, (1.04, 1.06, 1.12)),
        ("FluffyTail_4", 0.152, (0.0, 0.20, 0.75), m_fur, (1.00, 1.12, 0.98)),
        ("TailAccent",   0.112, (0.0, 0.11, 0.72), m_cream, (0.94, 1.02, 0.92)),
        ("FluffyTail_Stripe", 0.142, (0.0, 0.34, 0.54), m_fur_dk, (1.04, 0.95, 0.72)),
    ]
    for tname, trad, tpos, tmat, tscl in tail_puffs:
        mc.add_sphere(tname, trad, tpos, tmat, scale=tscl, segs=13, rings=9)

    return mc.export_glb(
        "squirrel.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=6800,
        preview_name="p7_squirrel.png",
        preview_yaw=34.0,
        preview_pitch=14.0,
    )


def build_blue_butterfly():
    """Crisp sculpted Miyazaki Morpho-Blue Butterfly — zero ground block, symmetric clean wings & cute dark-indigo body!"""
    mc.clean_scene_keep_mcp()
    m_body = mc.make_mat("FlyBody", "#2A3256", roughness=0.58)
    m_head_shine = mc.make_mat("FlyEye", "#FFFFFF", roughness=0.10, emission_hex="#FFFFFF", emission_strength=1.2)
    m_wing_a = mc.make_mat("FlyWingMain", "#36B4EC", roughness=0.22, coat=0.65, emission_hex="#2AA8E8", emission_strength=0.95)
    m_wing_b = mc.make_mat("FlyWingGlow", "#8CE8FF", roughness=0.18, coat=0.75, emission_hex="#7AE2FF", emission_strength=1.35)
    m_rim = mc.make_mat("FlyWingRim", "#1D4A7E", roughness=0.45)

    # Cute plump dark-indigo butterfly body centered horizontally at z=0.38 facing -Y (front)
    bx, by, bz = 0.0, 0.0, 0.38
    mc.add_sphere("Thorax", 0.068, (bx, by - 0.02, bz), m_body, scale=(0.86, 1.48, 0.86), segs=12, rings=9)
    mc.add_sphere("Abdomen", 0.052, (bx, by + 0.13, bz - 0.015), m_body, scale=(0.76, 2.05, 0.78), segs=10, rings=8)
    mc.add_sphere("Head", 0.062, (bx, by - 0.145, bz + 0.022), m_body, segs=12, rings=9)
    for side in (-1, 1):
        mc.add_sphere(f"Eye_{side}", 0.018, (side * 0.036, by - 0.192, bz + 0.036), m_head_shine, segs=7, rings=5)
        mc.add_tube(
            f"Antenna_{side}",
            [
                (Vector((side * 0.024, by - 0.175, bz + 0.058)), 0.011),
                (Vector((side * 0.065, by - 0.255, bz + 0.135)), 0.009),
                (Vector((side * 0.105, by - 0.310, bz + 0.165)), 0.008),
            ],
            m_body,
            segs=6,
        )
        mc.add_sphere(f"AntTip_{side}", 0.018, (side * 0.105, by - 0.310, bz + 0.165), m_body, segs=8, rings=5)

    # 4 crisp symmetric layered butterfly wings in a clean horizontal wing plane (hinged cleanly at x = ±0.045!)
    # No skewed multi-axis Euler rotations -> ZERO dark-taco clipping when flapping!
    for side in (-1, 1):
        # Upper Forewing (larger teardrop fanning outward and slightly forward)
        mc.add_sphere(
            f"ForeRim_{side}",
            0.225,
            (side * 0.255, by - 0.085, bz + 0.010),
            m_rim,
            scale=(1.22, 0.94, 0.085),
            rot=(0, 0, side * -18),
            segs=16,
            rings=8,
        )
        mc.add_sphere(
            f"Emissive_Fore_{side}",
            0.192,
            (side * 0.245, by - 0.082, bz + 0.010),
            m_wing_a,
            scale=(1.18, 0.90, 0.118),
            rot=(0, 0, side * -18),
            segs=16,
            rings=8,
        )
        mc.add_sphere(
            f"Emissive_ForeSpot_{side}",
            0.102,
            (side * 0.265, by - 0.105, bz + 0.010),
            m_wing_b,
            scale=(1.12, 0.84, 0.145),
            rot=(0, 0, side * -18),
            segs=12,
            rings=6,
        )
        # Lower Hindwing (rounded scalloped lower wing overlapping cleanly behind forewing)
        mc.add_sphere(
            f"HindRim_{side}",
            0.162,
            (side * 0.185, by + 0.125, bz - 0.005),
            m_rim,
            scale=(1.02, 1.15, 0.085),
            rot=(0, 0, side * 20),
            segs=14,
            rings=8,
        )
        mc.add_sphere(
            f"Emissive_Hind_{side}",
            0.136,
            (side * 0.178, by + 0.122, bz - 0.005),
            m_wing_a,
            scale=(0.98, 1.10, 0.118),
            rot=(0, 0, side * 20),
            segs=14,
            rings=8,
        )

    return mc.export_glb(
        "blue_butterfly.glb",
        ground_to_zero=False,
        max_radius=0.58,
        max_tris=4200,
        preview_name="p7_blue_butterfly.png",
        preview_yaw=16.0,
        preview_pitch=22.0,
    )


def build_hedgehog():
    mc.clean_scene_keep_mcp()
    m_face = mc.make_mat("HogFace", "#F2DEC5", roughness=0.80)
    m_belly = mc.make_mat("HogBelly", "#E6CEB1", roughness=0.82)
    m_quill_a = mc.make_mat("HogQuillA", "#8B6647", roughness=0.84)
    m_quill_b = mc.make_mat("HogQuillB", "#AE8661", roughness=0.82)
    m_dark = mc.make_mat("HogDark", "#2A1E17", roughness=0.14, coat=0.70)
    m_blush = mc.make_mat("HogBlush", "#F6A4A6", roughness=0.76)
    m_berry = mc.make_mat("HogBerry", "#E04448", roughness=0.30, coat=0.65)
    m_leaf = mc.make_mat("HogLeaf", "#62A84C", roughness=0.72)

    # Cozy plump hedgehog cream face & cute snout clearly uncovered in front (-Y) + bright readable eyes!
    m_shine = mc.make_mat("HogShine", "#FFFFFF", roughness=0.05, emission_hex="#FFFFFF", emission_strength=1.4)
    mc.add_sphere("Belly", 0.215, (0.0, 0.04, 0.155), m_belly, scale=(1.04, 1.16, 0.66), segs=15, rings=10)
    mc.add_sphere("Head", 0.192, (0.0, -0.21, 0.205), m_face, scale=(1.06, 1.06, 0.90), segs=16, rings=11)
    mc.add_sphere("Snout", 0.092, (0.0, -0.375, 0.172), m_face, scale=(0.92, 1.12, 0.76), segs=11, rings=8)
    mc.add_sphere("Nose", 0.038, (0.0, -0.472, 0.186), m_dark, scale=(1.18, 0.85, 0.92), segs=9, rings=6)

    for side in (-1, 1):
        mc.add_sphere(f"Ear_{side}", 0.062, (side * 0.170, -0.17, 0.332), m_face, scale=(0.64, 0.82, 1.08), rot=(0, side * 18, 0), segs=9, rings=6)
        # Proud glossy bead eyes clearly resting ON the front cheek surface (never buried!) + sparkling eye shine
        mc.add_sphere(f"Eye_{side}", 0.042, (side * 0.106, -0.365, 0.252), m_dark, segs=10, rings=7)
        mc.add_sphere(f"Emissive_EyeShine_{side}", 0.013, (side * 0.106 + 0.012, -0.400, 0.266), m_shine, segs=6, rings=5)
        mc.add_sphere(f"Blush_{side}", 0.042, (side * 0.155, -0.325, 0.184), m_blush, scale=(1.15, 0.48, 0.72), segs=8, rings=5)
        mc.add_sphere(f"PawF_{side}", 0.058, (side * 0.14, -0.24, 0.044), m_face, scale=(0.95, 1.28, 0.58), segs=9, rings=6)
        mc.add_sphere(f"PawB_{side}", 0.058, (side * 0.16, 0.16, 0.044), m_face, scale=(0.95, 1.22, 0.58), segs=9, rings=6)

    # Cozy rounded warm-cocoa quill coat with smooth plump teardrop clay spines (zero spiky pineapple crown!)
    dc = Vector((0.0, 0.11, 0.255))
    mc.add_sphere("QuillDome", 0.265, dc, m_quill_a, scale=(1.08, 1.14, 0.94), segs=16, rings=11)
    rings_spec = [(0.19, 0.255, 8, 52), (0.31, 0.195, 7, 34), (0.41, 0.105, 4, 16)]
    qi = 0
    for z_off, r_xy, n_q, tilt in rings_spec:
        for k in range(n_q):
            a = -0.15 + (k / max(1, n_q)) * math.tau
            qx = math.cos(a) * r_xy * 1.02
            qy = 0.11 + math.sin(a) * r_xy * 1.06
            if qy < -0.04:
                continue  # keep adorable cream face & ears completely uncovered!
            rot_x = math.sin(a) * tilt
            rot_y = -math.cos(a) * tilt
            mc.add_sphere(
                f"Quill_{qi}",
                0.054,
                (qx, qy, z_off + 0.045),
                m_quill_b if qi % 2 == 0 else m_quill_a,
                scale=(0.82, 0.82, 1.65),
                rot=(rot_x, rot_y, 0),
                segs=7,
                rings=5,
            )
            qi += 1

    # 2 adorable glossy red forest berries + a green leaf perched cleanly atop the cozy quill mantle!
    mc.add_sphere("BackBerry_0", 0.070, (-0.065, 0.12, 0.505), m_berry, segs=10, rings=7)
    mc.add_sphere("BackBerry_1", 0.060, (0.068, 0.18, 0.490), m_berry, segs=10, rings=7)
    mc.add_sphere("BackLeaf", 0.068, (0.0, 0.08, 0.535), m_leaf, scale=(1.55, 0.72, 0.28), rot=(14, -22, 24), segs=9, rings=5)

    return mc.export_glb(
        "hedgehog.glb",
        ground_to_zero=True,
        max_radius=0.56,
        max_tris=6800,
        preview_name="p7_hedgehog.png",
        preview_yaw=26.0,
        preview_pitch=18.0,
    )


def build_aurora_deer():
    mc.clean_scene_keep_mcp()
    m_cream = mc.make_mat("DeerCream", "#F7EEFF", roughness=0.72)
    m_lilac = mc.make_mat("DeerLilac", "#CFA9F4", roughness=0.70)
    m_hoof = mc.make_mat("DeerHoof", "#7A699C", roughness=0.45)
    m_antler = mc.make_mat("DeerAntler", "#FFF6E8", roughness=0.35, coat=0.45)
    m_glow_aqua = mc.make_mat("DeerGlowAqua", "#3AD0F2", roughness=0.18, coat=0.55, emission_hex="#34C4EE", emission_strength=0.95)
    m_glow_pink = mc.make_mat("DeerGlowPink", "#EA7CD8", roughness=0.18, coat=0.55, emission_hex="#E674D6", emission_strength=0.95)
    m_glow_gold = mc.make_mat("DeerGlowGold", "#FFC842", roughness=0.18, coat=0.55, emission_hex="#FFC238", emission_strength=1.10)
    m_eye = mc.make_mat("DeerEye", "#2C2040", roughness=0.08, coat=0.88)

    # Graceful seated/standing celestial fawn silhouette!
    mc.add_sphere("Torso", 0.21, (0.0, 0.05, 0.38), m_cream, scale=(0.94, 1.48, 0.88), segs=20, rings=14)
    mc.add_sphere("BackMantle", 0.175, (0.0, 0.08, 0.455), m_lilac, scale=(0.94, 1.30, 0.62), segs=16, rings=11)
    mc.add_sphere("ChestFluff", 0.145, (0.0, -0.18, 0.43), m_cream, scale=(0.98, 0.86, 1.05), segs=14, rings=10)
    mc.add_sphere("Tail", 0.078, (0.0, 0.35, 0.46), m_cream, scale=(0.76, 1.15, 0.92), rot=(-32, 0, 0), segs=10, rings=8)

    # 4 delicate slender legs with pastel indigo hooves
    for lx, ly in [(-0.11, -0.15), (0.11, -0.15), (-0.115, 0.22), (0.115, 0.22)]:
        mc.add_cyl(f"Leg_{lx:+.2f}_{ly:+.2f}", 0.044, 0.056, 0.30, (lx, ly, 0.17), m_cream, segs=10, bevel_w=0.008, bevel_segs=1)
        mc.add_cyl(f"Hoof_{lx:+.2f}_{ly:+.2f}", 0.048, 0.042, 0.068, (lx, ly, 0.036), m_hoof, segs=10, bevel_w=0.010, bevel_segs=1)

    # Graceful curved neck + serene fawn head facing -Y
    mc.add_tube("Neck", [(Vector((0.0, -0.16, 0.44)), 0.115), (Vector((0.0, -0.22, 0.64)), 0.088), (Vector((0.0, -0.24, 0.76)), 0.078)], m_cream, segs=12)
    hx, hy, hz = 0.0, -0.26, 0.78
    mc.add_sphere("Head", 0.145, (hx, hy, hz), m_cream, scale=(0.96, 1.12, 0.96), segs=18, rings=14)
    mc.add_sphere("Snout", 0.082, (0.0, hy - 0.14, hz - 0.042), m_cream, scale=(0.92, 1.24, 0.78), segs=12, rings=9)
    mc.add_sphere("Nose", 0.025, (0.0, hy - 0.23, hz - 0.025), m_hoof, scale=(1.15, 0.8, 0.88), segs=9, rings=6)
    mc.add_sphere("Emissive_ForeheadGem", 0.030, (0.0, hy - 0.132, hz + 0.075), m_glow_aqua, scale=(0.85, 0.55, 1.15), segs=9, rings=6)

    for side in (-1, 1):
        mc.add_sphere(f"Eye_{side}", 0.032, (side * 0.092, hy - 0.105, hz + 0.018), m_eye, segs=10, rings=8)
        mc.add_sphere(f"Ear_{side}", 0.080, (side * 0.155, hy + 0.02, hz + 0.085), m_lilac, scale=(1.35, 0.55, 0.72), rot=(0, side * -28, side * -12), segs=10, rings=8)

    # Majestic branching pearl-white antlers blooming with glowing aurora blossoms & stars!
    for side in (-1, 1):
        main_pts = [
            (Vector((side * 0.065, hy + 0.02, hz + 0.11)), 0.024),
            (Vector((side * 0.165, hy + 0.05, hz + 0.28)), 0.020),
            (Vector((side * 0.285, hy + 0.02, hz + 0.44)), 0.015),
            (Vector((side * 0.345, hy - 0.04, hz + 0.54)), 0.010),
        ]
        mc.add_tube(f"AntlerMain_{side}", main_pts, m_antler, segs=8)
        tine1 = [(Vector((side * 0.165, hy + 0.05, hz + 0.28)), 0.016), (Vector((side * 0.135, hy - 0.08, hz + 0.42)), 0.010)]
        tine2 = [(Vector((side * 0.245, hy + 0.03, hz + 0.38)), 0.014), (Vector((side * 0.365, hy + 0.10, hz + 0.42)), 0.009)]
        mc.add_tube(f"AntlerTineA_{side}", tine1, m_antler, segs=7)
        mc.add_tube(f"AntlerTineB_{side}", tine2, m_antler, segs=7)

        # Blooming glowing 5-petal star flowers crowning the antlers!
        for bname, bpos, bmat, bsc in [
            (f"BloomA_{side}", (side * 0.135, hy - 0.08, hz + 0.44), m_glow_pink, 1.0),
            (f"BloomB_{side}", (side * 0.345, hy - 0.04, hz + 0.56), m_glow_aqua, 0.92),
            (f"BloomC_{side}", (side * 0.365, hy + 0.10, hz + 0.44), m_glow_gold, 0.78),
        ]:
            bx, by, bz = bpos
            mc.add_sphere(f"Emissive_{bname}_Core", 0.024 * bsc, bpos, m_glow_gold, segs=8, rings=6)
            for p in range(5):
                a = (p / 5.0) * math.tau
                mc.add_sphere(
                    f"Emissive_{bname}_P{p}",
                    0.026 * bsc,
                    (bx + math.cos(a) * 0.036 * bsc, by - 0.008, bz + math.sin(a) * 0.036 * bsc),
                    bmat,
                    scale=(1.25, 0.45, 0.85),
                    rot=(0, -math.degrees(a), 0),
                    segs=8,
                    rings=5,
                )

    # Delicate star-buds nestled gracefully right on the antler crown (no stray disconnected floating orbs!)
    for mi, (mx, my, mz, mat) in enumerate([
        (-0.22, hy + 0.02, hz + 0.36, m_glow_gold),
        (0.22, hy + 0.02, hz + 0.36, m_glow_aqua),
    ]):
        mc.add_sphere(f"Emissive_Star_{mi}", 0.024, (mx, my, mz), mat, segs=8, rings=6)

    return mc.export_glb(
        "aurora_deer.glb",
        ground_to_zero=True,
        max_radius=0.58,
        max_tris=8200,
        preview_name="p7_aurora_deer.png",
        preview_yaw=28.0,
        preview_pitch=14.0,
    )


def build_growth_potion():
    mc.clean_scene_keep_mcp()
    m_glass = mc.make_mat("PotGlass", "#E6FCF2", roughness=0.06, coat=0.95, alpha=0.38)
    m_elixir = mc.make_mat("PotElixir", "#28C76A", roughness=0.18, coat=0.65, emission_hex="#2AD672", emission_strength=1.05)
    m_bubble = mc.make_mat("PotBubble", "#8CF5B8", roughness=0.14, emission_hex="#7AF0AA", emission_strength=1.35)
    m_cork = mc.make_mat("PotCork", "#C89564", roughness=0.88)
    m_twine = mc.make_mat("PotTwine", "#F4E2BE", roughness=0.84)
    m_gold = mc.make_mat("PotGold", "#E8BE5E", roughness=0.30, metallic=0.60)
    m_leaf = mc.make_mat("PotLeaf", "#62B854", roughness=0.68)

    # Luminous mint-emerald magic elixir sphere nestled inside round apothecary bottle
    mc.add_sphere("Emissive_Elixir", 0.275, (0.0, 0.0, 0.295), m_elixir, scale=(1.04, 1.04, 0.90), segs=22, rings=16)
    for bi, (bx, by, bz, br) in enumerate([
        (-0.10, -0.06, 0.44, 0.044),
        (0.08, -0.08, 0.49, 0.036),
        (0.0, 0.04, 0.62, 0.028),
        (-0.14, 0.06, 0.34, 0.030),
    ]):
        mc.add_sphere(f"Emissive_Bubble_{bi}", br, (bx, by, bz), m_bubble, segs=10, rings=7)

    # Plump transparent round-bellied glass flask shell + flared neck lip
    flask_prof = [
        (0.16, 0.0),
        (0.27, 0.06),
        (0.35, 0.19),
        (0.36, 0.33),
        (0.28, 0.47),
        (0.15, 0.56),
        (0.13, 0.70),
        (0.175, 0.74),
        (0.170, 0.78),
        (0.125, 0.78),
    ]
    mc.add_lathe("GlassFlask", flask_prof, (0.0, 0.0, 0.0), m_glass, segs=28, cap_bottom=True, cap_top=True)

    # Warm cork stopper + cream twine collar + tiny leaf charm & golden medallion
    mc.add_cyl("CorkStopper", 0.105, 0.128, 0.16, (0.0, 0.0, 0.81), m_cork, segs=16, bevel_w=0.018, bevel_segs=2)
    mc.add_torus("NeckTwineA", 0.142, 0.020, (0.0, 0.0, 0.61), m_twine, maj_segs=20, min_segs=8)
    mc.add_torus("NeckTwineB", 0.140, 0.018, (0.0, 0.0, 0.648), m_twine, maj_segs=20, min_segs=8)
    mc.add_sphere("CharmLeaf", 0.068, (0.14, -0.11, 0.56), m_leaf, scale=(1.35, 0.48, 0.82), rot=(18, -32, 26), segs=10, rings=7)

    # Golden emblem rim on front of bottle belly
    mc.add_torus("FrontSealRim", 0.095, 0.016, (0.0, -0.355, 0.31), m_gold, maj_segs=18, min_segs=7, rot=(90, 0, 0))
    mc.add_sphere("Emissive_SealGem", 0.062, (0.0, -0.372, 0.31), m_bubble, scale=(1.0, 0.42, 1.0), segs=10, rings=7)

    return mc.export_glb(
        "growth_potion.glb",
        ground_to_zero=True,
        max_radius=0.48,
        max_tris=5200,
        preview_name="p7_growth_potion.png",
        preview_yaw=14.0,
        preview_pitch=14.0,
    )


def run_batch7():
    res = []
    for fn in (
        build_snail,
        build_ladybug,
        build_sparrow,
        build_squirrel,
        build_blue_butterfly,
        build_hedgehog,
        build_aurora_deer,
        build_growth_potion,
    ):
        res.append(fn())
    mc.clean_scene_keep_mcp()
    return res

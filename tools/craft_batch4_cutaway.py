"""
Batch 4 — Hand-Sculpted Organic Underground Cutaway Cavern Diorama (underground_cutaway.glb)
Crafted in live Blender 4.2 MCP to match the reference concept art's curved glass cutaway:
  - Open arched front grotto facing -Y (Godot +Z toward camera!)
  - Stratified warm brown clay earth walls with organic cheek arches & arched brow
  - Wavy scalloped mossy overhanging grass skirt blending seamlessly with surface tiles
  - 64 individually sculpted multi-tone smooth clay pebbles embedded in earth strata & cavern floor rim
  - Twisted dangling tree roots & warm glowing golden fairy orbs nestled in ceiling pockets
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


def build_underground_cutaway():
    mc.clean_scene_keep_mcp()
    m_floor = mc.make_mat("CaveFloorSoil", "#5C3B24", roughness=0.92)
    m_soil_mid = mc.make_mat("CaveSoilMid", "#7F5436", roughness=0.90)
    m_soil_lt = mc.make_mat("CaveSoilLight", "#986944", roughness=0.88)
    m_soil_dk = mc.make_mat("CaveSoilDark", "#4B2E1B", roughness=0.94)
    m_grass_a = mc.make_mat("OverhangGrassA", "#73AA4B", roughness=0.82)
    m_grass_b = mc.make_mat("OverhangGrassB", "#88BD5B", roughness=0.80)
    m_pebble_a = mc.make_mat("ClayPebbleGray", "#9B9086", roughness=0.82)
    m_pebble_b = mc.make_mat("ClayPebbleOchre", "#BE9B74", roughness=0.84)
    m_pebble_c = mc.make_mat("ClayPebbleSlate", "#797478", roughness=0.82)
    m_root = mc.make_mat("HangRoot", "#8A5E3B", roughness=0.88)
    m_orb = mc.make_mat("CaveWarmOrb", "#FFE38A", roughness=0.14, emission_hex="#FFD05A", emission_strength=2.8)

    # 1. Smooth sculpted cavern floor base sitting right atop the wooden jar pedestal (z = -0.32 .. -0.02)
    mc.add_cyl("CavernFloor", 4.44, 4.48, 0.30, (0.0, 0.0, -0.17), m_floor, segs=44, bevel_w=0.06, bevel_segs=2)

    # Slight organic raised earth floor lip curving around the outer floor edge (z ≈ 0.0..0.14)
    mc.add_torus("FloorRimRoll", 4.18, 0.24, (0.0, 0.0, 0.02), m_soil_dk, maj_segs=42, min_segs=10, scale=(1.0, 1.0, 0.65))

    # 2. Thick contoured clay soil cross-section shell with WIDE ARCHED FRONT GROTTO WINDOW facing -Y!
    # Angle convention in XY: -pi/2 (-90 deg) is front (-Y -> Godot +Z).
    # Back & sides wrap cleanly; front arch dips organically on left (-155..-120) & right (-60..-25)
    # and arches gracefully high across the front center (-120..-60) revealing glowing spring, crystal & mole!
    bm = bmesh.new()
    n_ang = 56
    r_out = 4.50
    r_in = 3.74
    z_top_soil = 1.66

    top_out_ring = []
    top_in_ring = []
    bot_out_ring = []
    bot_in_ring = []

    for i in range(n_ang):
        a = (i / n_ang) * math.tau
        # Angular distance from front center (-pi/2)
        d_front = math.atan2(math.sin(a + math.pi * 0.5), math.cos(a + math.pi * 0.5))
        ad = abs(d_front)

        # Compute sculpted cavern arch height (z_arch_bot):
        # - Front center (ad < 0.72 rad ≈ 41°): high arched ceiling brow at z ≈ 1.24..1.38
        # - Front left/right cheeks (0.72 .. 1.32 rad ≈ 41°..76°): smooth curved clay grotto wall sweeping down to floor!
        # - Back half (ad >= 1.32 rad): solid warm cavern back-wall reaching down to floor z = -0.05!
        if ad < 0.78:
            # Smooth parabolic arch opening across front window!
            u = ad / 0.78
            z_bot = 1.34 - (u * u) * 0.34
            # Slight subtle organic wobble along brow
            z_bot += math.sin(a * 9.0) * 0.035
            r_in_eff = r_in + 0.16 * (1.0 - u * u)
        elif ad < 1.36:
            # Smooth S-curve sweeping down from cheek arch to cavern floor
            u = (ad - 0.78) / (1.36 - 0.78)
            smooth_u = u * u * (3.0 - 2.0 * u)
            z_bot = 1.00 * (1.0 - smooth_u) - 0.04 * smooth_u
            r_in_eff = r_in - 0.08 * smooth_u
        else:
            # Warm sculpted back wall (gentle inward earth undulations)
            z_bot = -0.05
            r_in_eff = r_in - 0.08 + math.sin(a * 5.0) * 0.08

        wobble_r = math.sin(a * 7.0) * 0.035
        ca, sa = math.cos(a), math.sin(a)
        top_out_ring.append(bm.verts.new((ca * (r_out + wobble_r), sa * (r_out + wobble_r), z_top_soil)))
        top_in_ring.append(bm.verts.new((ca * r_in_eff, sa * r_in_eff, z_top_soil)))
        bot_out_ring.append(bm.verts.new((ca * (r_out + wobble_r * 0.6), sa * (r_out + wobble_r * 0.6), z_bot)))
        bot_in_ring.append(bm.verts.new((ca * r_in_eff, sa * r_in_eff, z_bot + 0.06)))

    for i in range(n_ang):
        ni = (i + 1) % n_ang
        # Outer cross-section wall facing glass
        bm.faces.new((bot_out_ring[i], bot_out_ring[ni], top_out_ring[ni], top_out_ring[i]))
        # Inner cavern ceiling/wall
        bm.faces.new((top_in_ring[i], top_in_ring[ni], bot_in_ring[ni], bot_in_ring[i]))
        # Top lip connecting outer & inner
        bm.faces.new((top_out_ring[i], top_out_ring[ni], top_in_ring[ni], top_in_ring[i]))
        # Bottom sculpted arch rim connecting outer & inner
        bm.faces.new((bot_in_ring[i], bot_in_ring[ni], bot_out_ring[ni], bot_out_ring[i]))

    shell_obj = mc.link_mesh_obj("CutawaySoilShell", bm, m_soil_mid, loc=(0, 0, 0), smooth=True)
    mc.add_clay_wobble(shell_obj, amp=0.025, freq=2.2, seed=404, lock_bottom=False)

    # Secondary lighter clay stratum cushion hugging upper front & side brows (warm two-tone cross section!)
    mc.add_torus("SoilStratumBand", 4.30, 0.24, (0.0, 0.0, 1.50), m_soil_lt, maj_segs=48, min_segs=10, scale=(1.0, 1.0, 0.80))

    # 3. Wavy Scalloped Mossy Overhanging Grass Rim (blends seamlessly with surface grass edge at z ≈ 1.72..1.98!)
    bm_g = bmesh.new()
    n_g = 64
    g_prof = [
        (3.72, 1.94),
        (4.15, 1.98),
        (4.54, 1.92),
        (4.65, 1.78),
        (4.56, 1.62),
        (4.25, 1.56),
        (3.84, 1.64),
    ]
    g_rings = []
    for i in range(n_g):
        a = (i / n_g) * math.tau
        # Organic wavy scalloped overhanging grass lobes!
        lobe_r = 1.0 + 0.024 * math.sin(a * 16.0) + 0.014 * math.cos(a * 9.0)
        lobe_z = 0.045 * math.sin(a * 14.0 + 0.6) + 0.025 * math.cos(a * 7.0)
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for (pr, pz) in g_prof:
            # Make bottom overhanging grass lip droop organically like mossy turf!
            droop = lobe_z if pz < 1.76 else lobe_z * 0.22
            rr = pr * lobe_r if pr > 4.2 else pr
            ring.append(bm_g.verts.new((ca * rr, sa * rr, pz + droop)))
        g_rings.append(ring)

    np_g = len(g_prof)
    for i in range(n_g):
        ni = (i + 1) % n_g
        for p in range(np_g):
            np_i = (p + 1) % np_g
            bm_g.faces.new((g_rings[i][p], g_rings[ni][p], g_rings[ni][np_i], g_rings[i][np_i]))

    mc.link_mesh_obj("ScallopedGrassLip", bm_g, m_grass_a, loc=(0, 0, 0), smooth=True)

    # Extra plump bright-green mossy turf puffs tucked along the front scalloped grass rim
    rng = random.Random(808)
    for k in range(18):
        a = (k / 18.0) * math.tau + rng.uniform(-0.08, 0.08)
        r = 4.38 + rng.uniform(-0.10, 0.10)
        mc.add_sphere(
            f"RimMossPuff_{k}",
            rng.uniform(0.18, 0.28),
            (math.cos(a) * r, math.sin(a) * r, 1.88 + rng.uniform(-0.03, 0.03)),
            m_grass_b if k % 2 == 0 else m_grass_a,
            scale=(1.35, 1.15, 0.45),
            rot=(0, 0, math.degrees(a)),
            segs=10,
            rings=7,
        )

    # 4. 64 Individually Sculpted Multi-Tone Clay Pebbles embedded across the soil walls & cavern floor rim!
    peb_mats = [m_pebble_a, m_pebble_b, m_pebble_c]
    peb_idx = 0

    # 4a. Lower curved cavern floor pebble rim (34 smooth river stones facing outward along the glass base)
    for j in range(34):
        a = (j / 34.0) * math.tau + rng.uniform(-0.06, 0.06)
        r = rng.uniform(3.98, 4.40)
        mc.add_sphere(
            f"FloorPebble_{peb_idx}",
            rng.uniform(0.13, 0.22),
            (math.cos(a) * r, math.sin(a) * r, rng.uniform(-0.02, 0.14)),
            peb_mats[j % 3],
            scale=(rng.uniform(0.9, 1.45), rng.uniform(0.85, 1.25), rng.uniform(0.55, 0.85)),
            rot=(rng.uniform(-12, 12), rng.uniform(-12, 12), rng.uniform(0, 360)),
            segs=10,
            rings=7,
        )
        peb_idx += 1

    # 4b. Rich speckled clay cross-section pebbles & dark-earth granules studded across the upper brow & cheek walls!
    peb_mats_wall = [m_pebble_a, m_pebble_b, m_pebble_c, m_soil_dk]
    for j in range(56):
        a = (j / 56.0) * math.tau + rng.uniform(-0.04, 0.04)
        d_front = abs(math.atan2(math.sin(a + math.pi * 0.5), math.cos(a + math.pi * 0.5)))
        if d_front < 0.78:
            pz = rng.uniform(1.36, 1.62)
        elif d_front < 1.36:
            pz = rng.uniform(0.32, 1.58)
        else:
            pz = rng.uniform(0.28, 1.58)
        r = rng.uniform(4.36, 4.54)
        mc.add_sphere(
            f"WallPebble_{peb_idx}",
            rng.uniform(0.08, 0.17),
            (math.cos(a) * r, math.sin(a) * r, pz),
            peb_mats_wall[j % 4],
            scale=(rng.uniform(0.85, 1.35), rng.uniform(0.85, 1.30), rng.uniform(0.65, 1.0)),
            rot=(rng.uniform(-20, 20), rng.uniform(-20, 20), rng.uniform(0, 360)),
            segs=9,
            rings=6,
        )
        peb_idx += 1

    # 5. Twisted Hanging Tree Roots & 6 Warm Glowing Golden Fairy Orbs inside the cavern grotto!
    root_angles = [-2.22, -1.96, -1.55, -1.16, -0.88, -0.58, 0.5, 2.5]
    for ri, ang in enumerate(root_angles):
        ca, sa = math.cos(ang), math.sin(ang)
        r0 = 3.85
        pts = [
            (Vector((ca * r0, sa * r0, 1.52)), 0.068),
            (Vector((ca * (r0 - 0.10) + 0.08 * sa, sa * (r0 - 0.10) - 0.08 * ca, 1.24)), 0.044),
            (Vector((ca * (r0 - 0.16) - 0.05 * sa, sa * (r0 - 0.16) + 0.05 * ca, 0.96)), 0.022),
            (Vector((ca * (r0 - 0.12), sa * (r0 - 0.12), 0.76)), 0.010),
        ]
        mc.add_tube(f"DangleRoot_{ri}", pts, m_root, segs=7)

    # Warm glowing lantern orbs tucked gracefully along the left & right arched front cavern pockets!
    orb_specs = [
        (-2.12, 3.86, 1.06, 0.125),  # left front arch glow!
        (-1.02, 3.86, 1.06, 0.125),  # right front arch glow!
        (-2.48, 3.82, 0.72, 0.105),  # far left wall glow
        (-0.66, 3.82, 0.72, 0.105),  # far right wall glow
        (-1.82, 3.82, 1.24, 0.090),  # upper left arch sparkle
        (-1.32, 3.82, 1.24, 0.090),  # upper right arch sparkle
    ]
    for oi, (ang, rad, oz, orad) in enumerate(orb_specs):
        mc.add_sphere(f"Emissive_CavernOrb_{oi}", orad, (math.cos(ang) * rad, math.sin(ang) * rad, oz), m_orb, segs=10, rings=8)

    return mc.export_glb(
        "underground_cutaway.glb",
        ground_to_zero=False,
        max_radius=0.0,  # Keep exact world-scale radius ~4.65 matching TerrariumJar!
        max_tris=12000,
        ao_ground_z=-0.32,
        preview_name="p4_cutaway_front.png",
        preview_yaw=0.0,
        preview_pitch=14.0,
    )


def run_batch4():
    res = build_underground_cutaway()
    mc.clean_scene_keep_mcp()
    return res

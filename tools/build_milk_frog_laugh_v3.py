"""Build a studio-quality Laughing Milk Frog (milk_frog_laugh.glb) matching the 3-view turnaround sheet.

Uses PCHIP parametric 72-segment lofted surfaces (same studio sculpting technique as yellow_buddy.glb),
high-res voxel remeshing (0.006m body, 0.0045m 5-finger hands so fingers NEVER fuse into belly!),
exact Euclidean SDF Smile-U mouth carving with rolled lip rim, sculpted upper/lower white teeth rows,
grooved rosy tongue, sleek squinting eyes (^ ^), 3-toed chunky rounded olive-brown feet, and a
distortion-free rhythmic BellyLaugh skeletal animation (48-frame 1.6s loop, feet locked flat on Z=0).
"""

import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, "/home/jichi/tools/yellow_buddy_blender")
from build_yellow_buddy import (
    PCHIP,
    build_flat_capsule,
    create_loft_mesh,
    hex_to_rgba,
    lerp_rgba,
    make_material,
    set_smooth,
    smoothstep,
)

H = 1.38  # Laughing standing height (matches yellow_buddy.glb 1.44m slightly hunched!)
OUT_GLB = "/home/jichi/PocketTerrarium/assets/models/milk_frog_laugh.glb"
OUT_3VIEW = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch/milk_frog_laugh_v3_3views.png"
OUT_BLEND = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch/milk_frog_laugh_v3.blend"


def build_tube_loft(name, pts_xyz_rx_ry, n_steps=28, n_seg=22):
    """Smooth parallel-transport elliptical PCHIP tube (coords in meters!)."""
    n_in = len(pts_xyz_rx_ry)
    ts = [i / (n_in - 1) for i in range(n_in)]
    px = PCHIP(ts, [p[0] for p in pts_xyz_rx_ry])
    py = PCHIP(ts, [p[1] for p in pts_xyz_rx_ry])
    pz = PCHIP(ts, [p[2] for p in pts_xyz_rx_ry])
    pr1 = PCHIP(ts, [p[3] for p in pts_xyz_rx_ry])
    pr2 = PCHIP(ts, [p[4] for p in pts_xyz_rx_ry])

    samples = [
        (Vector((px(k / n_steps), py(k / n_steps), pz(k / n_steps))), pr1(k / n_steps), pr2(k / n_steps))
        for k in range(n_steps + 1)
    ]
    tangents = []
    for k in range(n_steps + 1):
        if k == 0:
            t = (samples[1][0] - samples[0][0]).normalized()
        elif k == n_steps:
            t = (samples[-1][0] - samples[-2][0]).normalized()
        else:
            t = (samples[k + 1][0] - samples[k - 1][0]).normalized()
        tangents.append(t)

    ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.85 else Vector((0, -1, 0))
    u_vec = tangents[0].cross(ref).normalized()
    v_vec = tangents[0].cross(u_vec).normalized()

    def make_ring(c, u, v, r1, r2):
        return [
            c + u * (r1 * math.cos(j / n_seg * math.tau)) + v * (r2 * math.sin(j / n_seg * math.tau))
            for j in range(n_seg)
        ]

    rings = []
    c0, r10, r20 = samples[0]
    t0 = tangents[0]
    for frac in (0.90, 0.55):
        sr = math.sqrt(max(0.01, 1.0 - frac * frac))
        rings.append(make_ring(c0 - t0 * (frac * 0.5 * (r10 + r20)), u_vec, v_vec, r10 * sr, r20 * sr))

    for k in range(n_steps + 1):
        ck, r1k, r2k = samples[k]
        tk = tangents[k]
        u_vec = (u_vec - tk * u_vec.dot(tk)).normalized()
        v_vec = tk.cross(u_vec).normalized()
        rings.append(make_ring(ck, u_vec, v_vec, r1k, r2k))

    ce, r1e, r2e = samples[-1]
    te = tangents[-1]
    for frac in (0.55, 0.90):
        sr = math.sqrt(max(0.01, 1.0 - frac * frac))
        rings.append(make_ring(ce + te * (frac * 0.5 * (r1e + r2e)), u_vec, v_vec, r1e * sr, r2e * sr))

    return create_loft_mesh(name, rings, True, True)


# ---------------------------------------------------------------------------
# 1. Exact Parametric Torso + Head Profile (Measured from 3-View Reference Sheet!)
# Columns: (z_norm, rx_torso, y_front, y_back) — facing -Y in Blender!
# ---------------------------------------------------------------------------
LAUGH_TORSO_PROFILE = [
    (0.256, 0.060, -0.050, +0.062),
    (0.270, 0.145, -0.105, +0.112),
    (0.295, 0.200, -0.158, +0.165),
    (0.330, 0.232, -0.202, +0.208),
    (0.380, 0.252, -0.236, +0.244),
    (0.440, 0.262, -0.250, +0.264),  # full plump lower potbelly & round lower back
    (0.500, 0.264, -0.248, +0.268),  # widest belly & arched back matching side/back views
    (0.565, 0.254, -0.228, +0.256),
    (0.630, 0.235, -0.198, +0.230),
    (0.700, 0.206, -0.172, +0.186),  # smooth continuous teardrop shoulder slope (zero hump!)
    (0.760, 0.168, -0.162, +0.136),  # sleek recessed bullfrog throat under laughing chin!
    (0.790, 0.148, -0.234, +0.110),  # cute solid lower chin projecting cleanly below mouth in 侧视图!
    (0.836, 0.138, -0.262, +0.070),  # open mouth & tapered snout zone
    (0.876, 0.136, -0.284, +0.032),  # upper lip overhang projecting clearly past belly in 侧视图!
    (0.910, 0.132, -0.298, -0.004),  # prominent rounded frog snout matching 侧视图!
    (0.948, 0.118, -0.280, -0.046),  # plump rounded forehead dome
    (0.975, 0.090, -0.240, -0.084),
    (0.992, 0.052, -0.198, -0.116),
    (1.000, 0.000, -0.158, -0.158),  # plump rounded head crown centered cleanly over front half!
]

_tz = [p[0] for p in LAUGH_TORSO_PROFILE]
T_RX = PCHIP(_tz, [p[1] for p in LAUGH_TORSO_PROFILE])
T_YF = PCHIP(_tz, [p[2] for p in LAUGH_TORSO_PROFILE])
T_YB = PCHIP(_tz, [p[3] for p in LAUGH_TORSO_PROFILE])


def sample_belly_y(x_m, z_m):
    """Return exact front surface Y (in meters) of the torso at world (x_m, z_m)."""
    zn = max(0.26, min(0.995, z_m / H))
    rx = max(0.01, T_RX(zn) * H)
    yf = T_YF(zn) * H
    yb = T_YB(zn) * H
    yc = 0.5 * (yf + yb)
    ry = max(0.01, 0.5 * (yb - yf))
    ux = max(-0.98, min(0.98, x_m / rx))
    return yc - ry * math.sqrt(max(0.0, 1.0 - ux * ux))


def build_torso_head_loft():
    n_seg = 72
    z_samples = []
    for k in range(10):
        z_samples.append(0.258 + (k / 10.0) * (0.300 - 0.258))
    for k in range(48):
        z_samples.append(0.300 + (k / 48.0) * (0.790 - 0.300))
    for k in range(34):
        z_samples.append(0.790 + (k / 34.0) * (0.955 - 0.790))
    for k in range(16):
        ang = (k / 16.0) * (math.pi * 0.488)
        z_samples.append(0.955 + math.sin(ang) * (0.9992 - 0.955))

    rings = []
    for zn in z_samples:
        rx = max(0.002, T_RX(zn))
        yf = T_YF(zn)
        yb = T_YB(zn)
        yc = 0.5 * (yf + yb)
        ry = max(0.002, 0.5 * (yb - yf))

        belly_w = smoothstep(0.30, 0.45, zn) * (1.0 - smoothstep(0.60, 0.78, zn))
        # Natural rounded frog-snout plan-view taper on head so Side View sees full open mouth gape!
        head_taper_w = smoothstep(0.74, 0.82, zn) * (1.0 - smoothstep(0.95, 0.995, zn))
        ring = []
        for j in range(n_seg):
            th = (j / n_seg) * math.tau
            ct, st = math.cos(th), math.sin(th)
            exp = 1.0 - 0.035 * belly_w
            sx = math.copysign(abs(ct) ** exp, ct)
            sy = math.copysign(abs(st) ** exp, st)
            front_m = max(0.0, -st)
            # Gently narrow the front half of the snout in X (keeps full cheek width in Front View,
            # while pulling lateral cheeks cleanly behind the mouth cavity in Side View!)
            x_taper = 1.0 - 0.24 * head_taper_w * (front_m ** 1.35)
            x = rx * sx * x_taper
            y = yc + ry * sy
            # Subtle plump snout lip contour around laughing mouth
            front_f = front_m ** 2.4
            muzzle = math.exp(-((zn - 0.898) / 0.028) ** 2)
            y -= 0.007 * front_f * muzzle
            ring.append(Vector((x * H, y * H, zn * H)))
        rings.append(ring)

    return create_loft_mesh("Part_TorsoHead", rings, True, True)


# ---------------------------------------------------------------------------
# 2. Chunky Tapered Frog Legs + 3-Toed Rounded Olive-Brown Feet (Measured from 3-View!)
# ---------------------------------------------------------------------------
LAUGH_LEG_PROFILE = [
    (0.050, 0.136, 0.182, -0.002, +0.064),
    (0.078, 0.132, 0.188, -0.012, +0.068),
    (0.118, 0.118, 0.198, -0.028, +0.074),
    (0.168, 0.096, 0.212, -0.050, +0.080),  # fuller plump rounded knee/calf
    (0.225, 0.072, 0.224, -0.070, +0.088),
    (0.285, 0.048, 0.230, -0.086, +0.096),
    (0.350, 0.032, 0.222, -0.092, +0.104),  # wide chubby hip flowing seamlessly into belly!
]

_lz = [p[0] for p in LAUGH_LEG_PROFILE]
L_XIN  = PCHIP(_lz, [p[1] for p in LAUGH_LEG_PROFILE])
L_XOUT = PCHIP(_lz, [p[2] for p in LAUGH_LEG_PROFILE])
L_YF   = PCHIP(_lz, [p[3] for p in LAUGH_LEG_PROFILE])
L_YB   = PCHIP(_lz, [p[4] for p in LAUGH_LEG_PROFILE])


def build_leg(side, sx):
    n_seg, n_z = 40, 34
    z0, z1 = 0.044, 0.345
    rings = []
    for k in range(n_z + 1):
        zn = z0 + (k / n_z) * (z1 - z0)
        xin, xout = L_XIN(zn), L_XOUT(zn)
        yf, yb = L_YF(zn), L_YB(zn)
        xc, rx = 0.5 * (xin + xout), 0.5 * (xout - xin)
        yc, ry = 0.5 * (yf + yb), 0.5 * (yb - yf)
        ring = []
        for j in range(n_seg):
            th = (j / n_seg) * math.tau
            ring.append(Vector((sx * (xc + rx * math.cos(th)) * H, (yc + ry * math.sin(th)) * H, zn * H)))
        if sx < 0:
            ring.reverse()
        rings.append(ring)
    return create_loft_mesh(f"Part_Leg_{side}", rings, True, True)


def build_3toed_foot(side, sx):
    """Build chunky, plump, thick 3-toed rounded olive-brown frog foot matching ALL 3 views of reference sheet!"""
    parts = []
    # 1. Chunky thick rounded heel & broad instep dome sitting flat on Z=0
    heel_pts = [
        (sx * 0.156, +0.076, 0.002, 0.044, 0.042),
        (sx * 0.158, +0.052, 0.000, 0.056, 0.050),
        (sx * 0.160, +0.018, 0.000, 0.062, 0.052),  # plump pebble heel matching 背视图!
        (sx * 0.172, -0.022, 0.000, 0.054, 0.056),  # thick broad forefoot dome
        (sx * 0.184, -0.050, 0.000, 0.044, 0.052),
    ]
    parts.append(build_flat_capsule(f"Part_FootPad_{side}", heel_pts, None))

    # 2. Smooth thick ankle collar blending calf into heel
    collar_rings = []
    for zn, xc, yc, rx, ry in [
        (0.032, 0.158, 0.026, 0.042, 0.048),
        (0.046, 0.158, 0.028, 0.032, 0.040),
        (0.060, 0.158, 0.028, 0.028, 0.036),
        (0.074, 0.158, 0.028, 0.026, 0.034),
    ]:
        ring = [Vector((sx * (xc + rx * math.cos(j / 32 * math.tau)) * H, (yc + ry * math.sin(j / 32 * math.tau)) * H, zn * H)) for j in range(32)]
        if sx < 0:
            ring.reverse()
        collar_rings.append(ring)
    parts.append(create_loft_mesh(f"Part_FootCollar_{side}", collar_rings, True, True))

    # 3. THREE plump, chubby, stubby thick rounded toes with crisp toe clefts (matching 正视图 & 侧视图!)
    toe_configs = [
        # Inner toe
        [
            (sx * 0.145, -0.012, 0.000, 0.044, 0.028),
            (sx * 0.136, -0.052, 0.000, 0.039, 0.026),
            (sx * 0.132, -0.084, 0.000, 0.033, 0.024),
            (sx * 0.133, -0.100, 0.001, 0.026, 0.020),
        ],
        # Middle toe
        [
            (sx * 0.172, -0.012, 0.000, 0.046, 0.030),
            (sx * 0.184, -0.054, 0.000, 0.041, 0.028),
            (sx * 0.194, -0.090, 0.000, 0.035, 0.025),
            (sx * 0.199, -0.107, 0.001, 0.027, 0.021),
        ],
        # Outer toe
        [
            (sx * 0.194, -0.006, 0.000, 0.043, 0.028),
            (sx * 0.220, -0.042, 0.000, 0.038, 0.026),
            (sx * 0.240, -0.072, 0.000, 0.031, 0.023),
            (sx * 0.249, -0.087, 0.001, 0.025, 0.019),
        ],
    ]
    for tidx, tpts in enumerate(toe_configs):
        parts.append(build_flat_capsule(f"Part_Toe{tidx}_{side}", tpts, None))

    return parts


# ---------------------------------------------------------------------------
# 3. Seamless Upper Arms (merged into Torso remesh -> ZERO shoulder seam in Back/Front/Side!)
#    + Separate Fine-Remeshed 5-Finger Olive-Taupe Hands seated seamlessly into Wrist Cuff!
# ---------------------------------------------------------------------------
def build_arm_tube_for_torso_weld(side, sx):
    """Upper arm + elbow + forearm swept cleanly along the teardrop slope so
    voxel-remeshing with Torso creates 100% SEAMLESS teardrop shoulders (ZERO hump in 背视图!)"""
    def belly_pt(x_abs, z_norm, offset_out=0.0):
        xm = sx * x_abs * H
        zm = z_norm * H
        ym = sample_belly_y(xm, zm) - offset_out
        return xm, ym, zm

    wr_x, wr_y, wr_z = belly_pt(0.148, 0.422, 0.022)
    fa_x, fa_y, fa_z = belly_pt(0.236, 0.450, 0.033)
    arm_pts = [
        # Deeply buried smoothly INSIDE upper teardrop contour -> ONE unbroken curve in 背视图!
        (sx * 0.112 * H,  +0.024 * H, 0.748 * H, 0.056 * H, 0.068 * H),
        (sx * 0.168 * H,  +0.016 * H, 0.678 * H, 0.058 * H, 0.070 * H),
        (sx * 0.232 * H,  -0.002 * H, 0.605 * H, 0.058 * H, 0.066 * H),
        # Plump rounded elbow hugging the side (natural armpit fold in Front, sleek curve in Back!)
        (sx * 0.278 * H,  -0.038 * H, 0.528 * H, 0.054 * H, 0.060 * H),
        (sx * 0.272 * H,  -0.104 * H, 0.472 * H, 0.048 * H, 0.052 * H),
        # Forearm sweeping cleanly all the way into wrist/palm -> ZERO ridge on yellow forearm!
        (fa_x, fa_y, fa_z, 0.042 * H, 0.039 * H),
        (wr_x, wr_y, wr_z, 0.036 * H, 0.026 * H),
    ]
    return build_tube_loft(f"ArmWeld_{side}", arm_pts, n_steps=38, n_seg=24)


def build_5finger_hand(side, sx):
    """Build sleek olive-taupe palm + 5 plump curved tapered fingers wrapping cleanly
    onto the cream belly (remeshed separately at 0.0042m -> ZERO finger-to-belly fusion!)"""
    parts = []

    def belly_pt(x_abs, z_norm, offset_out=0.0):
        xm = sx * x_abs * H
        zm = z_norm * H
        ym = sample_belly_y(xm, zm) - offset_out
        return xm, ym, zm

    # Start palm cleanly tucked inside the olive wrist zone (no outer sleeve sitting on yellow forearm!)
    hand_base = [
        (*belly_pt(0.166, 0.427, 0.023), 0.031 * H, 0.022 * H),
        (*belly_pt(0.140, 0.423, 0.022), 0.037 * H, 0.024 * H),
        (*belly_pt(0.116, 0.419, 0.020), 0.039 * H, 0.021 * H),
    ]
    parts.append(build_tube_loft(f"HandPalm_{side}", hand_base, n_steps=16, n_seg=18))

    finger_specs = [
        # Thumb (curving smoothly up-inward on upper palm edge matching 正视图 & 侧视图!)
        ("Thumb", [
            (*belly_pt(0.146, 0.448, 0.019), 0.020 * H, 0.016 * H),
            (*belly_pt(0.108, 0.470, 0.018), 0.0185 * H, 0.0145 * H),
            (*belly_pt(0.072, 0.472, 0.016), 0.016 * H, 0.013 * H),
            (*belly_pt(0.048, 0.465, 0.014), 0.0125 * H, 0.011 * H),
        ]),
        # Index (curving softly inward toward centerline)
        ("Index", [
            (*belly_pt(0.124, 0.438, 0.018), 0.0170 * H, 0.0140 * H),
            (*belly_pt(0.080, 0.436, 0.017), 0.0155 * H, 0.0130 * H),
            (*belly_pt(0.040, 0.430, 0.015), 0.0140 * H, 0.0118 * H),
            (*belly_pt(0.016, 0.424, 0.013), 0.0112 * H, 0.0098 * H),
        ]),
        # Middle (longest, nearly touching opposite hand at center!)
        ("Middle", [
            (*belly_pt(0.120, 0.415, 0.018), 0.0170 * H, 0.0140 * H),
            (*belly_pt(0.074, 0.412, 0.017), 0.0155 * H, 0.0130 * H),
            (*belly_pt(0.034, 0.408, 0.015), 0.0140 * H, 0.0118 * H),
            (*belly_pt(0.012, 0.404, 0.013), 0.0112 * H, 0.0098 * H),
        ]),
        # Ring
        ("Ring", [
            (*belly_pt(0.124, 0.393, 0.018), 0.0162 * H, 0.0135 * H),
            (*belly_pt(0.080, 0.390, 0.017), 0.0148 * H, 0.0125 * H),
            (*belly_pt(0.044, 0.386, 0.015), 0.0134 * H, 0.0112 * H),
            (*belly_pt(0.023, 0.383, 0.013), 0.0108 * H, 0.0092 * H),
        ]),
        # Pinky
        ("Pinky", [
            (*belly_pt(0.132, 0.373, 0.018), 0.0150 * H, 0.0125 * H),
            (*belly_pt(0.096, 0.368, 0.016), 0.0135 * H, 0.0114 * H),
            (*belly_pt(0.066, 0.364, 0.014), 0.0122 * H, 0.0102 * H),
            (*belly_pt(0.046, 0.362, 0.012), 0.0100 * H, 0.0085 * H),
        ]),
    ]
    for fname, fpts in finger_specs:
        parts.append(build_tube_loft(f"Finger_{fname}_{side}", fpts, n_steps=16, n_seg=14))

    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    hand_obj = bpy.context.view_layer.objects.active
    hand_obj.name = f"Hand5_{side}"

    rem = hand_obj.modifiers.new("RemeshHand", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = 0.0044
    rem.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="RemeshHand")

    sm = hand_obj.modifiers.new("SmoothHand", "SMOOTH")
    sm.factor = 0.50
    sm.iterations = 4
    bpy.ops.object.modifier_apply(modifier="SmoothHand")

    set_smooth(hand_obj)
    return hand_obj


# ---------------------------------------------------------------------------
# 4. True 3D Open-Mouth Boolean Cutter + Sculpted Eyes + Crisp Teeth & Tongue!
# ---------------------------------------------------------------------------
MOUTH_W = 0.128
MOUTH_Z_TOP_MID = 0.878 * H
MOUTH_Z_CORNER  = 0.890 * H
MOUTH_Z_BOT_MID = 0.796 * H


def _mouth_z_top(x):
    t = min(1.25, abs(x) / MOUTH_W)
    return MOUTH_Z_TOP_MID + (MOUTH_Z_CORNER - MOUTH_Z_TOP_MID) * (t ** 1.85)


def _mouth_z_bot(x):
    t = min(1.25, abs(x) / MOUTH_W)
    return MOUTH_Z_BOT_MID + (MOUTH_Z_CORNER - MOUTH_Z_BOT_MID) * (t ** 1.95)


def build_3d_mouth_cutter():
    """Build a smooth 3D wedge/peanut mouth cutter that cuts CLEANLY through the front snout
    above the solid lower chin (z_bot >= 0.796) and back to the cheek hinge (y = -0.195*H)
    so the dark open mouth gape, teeth, tongue & lower chin shine cleanly in BOTH 正视图 & 侧视图!"""
    y_slices = [
        # (y_norm, x_half_m, z_bot_norm, z_top_norm, u_curve)
        (-0.148, 0.036, 0.828, 0.864, 0.0),
        (-0.168, 0.086, 0.814, 0.876, 0.35),
        (-0.192, 0.118, 0.802, 0.882, 0.78),
        (-0.214, 0.132, 0.797, 0.883, 0.96),  # cheek corner plane directly under squinting eye!
        (-0.242, 0.150, 0.796, 0.883, 0.85),  # widens past tapered snout -> crisp open gape in 侧视图!
        (-0.280, 0.175, 0.796, 0.882, 0.50),
        (-0.345, 0.195, 0.797, 0.880, 0.25),
        (-0.425, 0.180, 0.800, 0.878, 0.15),
    ]
    n_seg = 56
    rings = []
    for yn, xh, zb, zt, u_curv in y_slices:
        zm = 0.5 * (zb + zt) * H
        zh = 0.5 * (zt - zb) * H
        ring = []
        for j in range(n_seg):
            th = (j / n_seg) * math.tau
            ct, st = math.cos(th), math.sin(th)
            if st >= 0.0:
                sx = math.copysign(abs(ct) ** 0.78, ct)
                sz = (abs(st) ** 0.72)
                x_loc = xh * sx
                corner_lift = u_curv * 0.015 * ((abs(sx)) ** 1.8)
                z_loc = zm + zh * sz + corner_lift
            else:
                sx = math.copysign(abs(ct) ** 0.92, ct)
                sz = -(abs(st) ** 0.95)
                x_loc = xh * sx
                z_loc = zm + zh * sz + u_curv * 0.012 * ((abs(sx)) ** 2.0)
            ring.append(Vector((x_loc, yn * H, z_loc)))
        rings.append(ring)
    return create_loft_mesh("Mouth_Cutter_3D", rings, True, True)


def sculpt_laughing_face_and_mouth(torso_obj, cutter_bvh):
    mesh = torso_obj.data
    n_verts = len(mesh.vertices)
    mouth_w = MOUTH_W
    z_top_mid = MOUTH_Z_TOP_MID
    z_corner  = MOUTH_Z_CORNER
    z_bot_mid = MOUTH_Z_BOT_MID
    mouth_z_top = _mouth_z_top
    mouth_z_bot = _mouth_z_bot

    eye_crease_mask = np.zeros(n_verts, dtype=np.float32)
    mouth_dark_mask = np.zeros(n_verts, dtype=np.float32)

    # PASS 1: Sculpt crisp curved squinting laughing eyes (⌒ ⌒) + EXACT BVH dark mouth interior!
    for i, v in enumerate(mesh.vertices):
        co = v.co
        x, y, z = co.x, co.y, co.z
        if z < 0.72 * H or y > -0.02:
            continue

        # 1. Crisp curved squinting laughing eyes (⌒  ⌒) matching 正视图 & 侧视图!
        if 0.878 * H < z < 0.985 * H and y < -0.10:
            hx = abs(x)
            hy = -(y + 0.140 * H)
            ang = math.atan2(hx, max(1e-4, hy))
            u_eye = (ang - 0.56) / 0.36
            u_c = max(-1.0, min(1.0, u_eye))
            z_eye = 0.923 * H + 0.016 * (1.0 - u_c * u_c) + 0.011 * u_c
            dz = z - z_eye
            da_end = max(0.0, abs(u_eye) - 1.0)
            rad = Vector((x, y + 0.140 * H, 0.0))
            if rad.length > 1e-5:
                rdir = rad.normalized()
                end_fade = math.exp(-(da_end / 0.15) ** 2)
                taper = max(0.0, 1.0 - 0.55 * (u_c * u_c))
                sig_z = 0.0064 * (0.60 + 0.40 * taper)
                crease = math.exp(-(dz / sig_z) ** 2) * end_fade * (0.45 + 0.55 * taper)
                if crease > 1e-4:
                    co -= rdir * (crease * 0.010)
                cheek_a = math.exp(-((ang - 0.56) / 0.38) ** 2)
                cheek_z = math.exp(-((z - (z_eye - 0.022)) / 0.017) ** 2)
                co += rdir * (0.008 * cheek_a * cheek_z)

                cm = math.exp(-(dz / (0.0066 * (0.62 + 0.38 * taper))) ** 2) * math.exp(-(da_end / 0.12) ** 2)
                if cm > 0.02:
                    eye_crease_mask[i] = min(1.0, cm * 1.48)

        # 2. EXACT BVH distance to Mouth_Cutter_3D -> paints ONLY the concave inner cavity dark maroon
        # with razor-crisp butter-yellow lip edge (ZERO dark smudging on outer cheeks or chin!)
        if 0.785 * H < z < 0.895 * H and abs(x) < 0.145 and y < -0.130 * H:
            loc, nrm, idx, dist = cutter_bvh.find_nearest(co)
            if loc is not None and dist < 0.0058:
                dm = 1.0 - smoothstep(0.0015, 0.0052, dist)
                # Keep outer yellow lip rim & front cheek skin razor-crisp!
                if z > mouth_z_top(x) - 0.002:
                    dm *= smoothstep(mouth_z_top(x) + 0.002, mouth_z_top(x) - 0.005, z)
                if z < mouth_z_bot(x) + 0.004:
                    dm *= smoothstep(mouth_z_bot(x) - 0.002, mouth_z_bot(x) + 0.006, z)
                if abs(x) > mouth_w * 0.90:
                    dm *= smoothstep(mouth_w * 1.04, mouth_w * 0.88, abs(x))
                if dm > 0.01:
                    mouth_dark_mask[i] = min(1.0, dm * 1.15)

    mesh.update()

    # Build BVH of carved torso so lip rim, teeth & tongue sit FLUSH with actual carved jaw (ZERO floating gap!)
    bm_t = bmesh.new()
    bm_t.from_mesh(torso_obj.data)
    bmesh.ops.triangulate(bm_t, faces=bm_t.faces)
    torso_bvh = BVHTree.FromBMesh(bm_t)
    bm_t.free()

    def sample_actual_jaw_y(xq, zq, fallback_y):
        hit = torso_bvh.ray_cast(Vector((xq, -0.55, zq)), Vector((0.0, 1.0, 0.0)), 0.65)
        if hit[0] is not None:
            return hit[0].y
        return fallback_y

    # Build crisp Pixar mouth interior (flush lip rim, distinct upper & lower white teeth, rosy tongue, deep throat!)
    mat_teeth  = make_material("Mat_MF_Teeth",  "#F8F5EE", roughness=0.22, subsurface=0.04, coat=0.25, coat_rough=0.14, specular=0.35)
    mat_lip    = make_material("Mat_MF_LipRim", "#521A20", roughness=0.50, subsurface=0.06, coat=0.08, coat_rough=0.25, specular=0.14)
    mat_gums   = make_material("Mat_MF_Gums",   "#6E242E", roughness=0.52, subsurface=0.08, coat=0.08, coat_rough=0.25, specular=0.14)
    mat_tongue = make_material("Mat_MF_Tongue", "#AE3E4C", roughness=0.42, subsurface=0.14, coat=0.14, coat_rough=0.22, specular=0.22)
    mat_throat = make_material("Mat_MF_Throat", "#22060A", roughness=0.92, subsurface=0.00, coat=0.00, specular=0.02)

    # 1. Inner lip U-collar seated FLUSH along actual carved lower jaw contour (ZERO air gap in 侧视图!)
    lip_pts = []
    for i in range(37):
        u = (i / 36.0) * 2.0 - 1.0
        lx = u * (mouth_w * 0.88)
        lz = mouth_z_bot(lx) - 0.002 * (1.0 - 0.4 * (u * u))
        ly = sample_actual_jaw_y(lx, lz - 0.008, -0.225 * H) + 0.006
        taper = 1.0 - 0.60 * (abs(u) ** 2.2)
        lip_pts.append((lx, ly, lz, 0.0065 * taper, 0.0040 * taper))
    lip_rim = build_tube_loft("Mouth_Lip_Rim", lip_pts, n_steps=32, n_seg=12)
    lip_rim.data.materials.append(mat_lip)

    # 2. Upper crisp white smile teeth arch (10 sculpted friendly teeth tucked neatly UNDER upper lip!)
    # Clearly visible in BOTH Front (正视图) AND Side (侧视图) without poking past the nose!
    y_upper_front = sample_actual_jaw_y(0.0, 0.892 * H, -0.285 * H)
    rings_u = []
    n_u, n_v, n_ut = 80, 14, 10
    for iu in range(n_u + 1):
        u = (iu / n_u) * 2.0 - 1.0
        ang = u * 1.24
        cx = math.sin(ang) * (mouth_w * 0.84)
        cy = (y_upper_front + 0.020) + (1.0 - math.cos(ang)) * 0.095
        z_lip = mouth_z_top(cx)
        h_loc = 0.024 * (1.0 - 0.22 * (u * u))
        d_loc = 0.012 * (1.0 - 0.16 * (u * u))
        cz = z_lip - 0.42 * h_loc
        tph = abs(math.sin(0.5 * math.pi * n_ut * (u + 1.0)))
        flute = 1.0 - 0.28 * ((1.0 - tph) ** 2.2)
        sc_z = 0.0042 * ((1.0 - tph) ** 2.2)
        nx_d, ny_d = math.sin(ang), -math.cos(ang)
        ring = []
        for iv in range(n_v):
            th = (iv / n_v) * math.tau
            c_th, s_th = math.cos(th), math.sin(th)
            ro = math.copysign(abs(c_th) ** 0.56, c_th) * (0.5 * d_loc) * (flute if c_th > 0 else 1.0)
            zo = math.copysign(abs(s_th) ** 0.52, s_th) * (0.5 * h_loc) + (sc_z * (-s_th) if s_th < 0 else 0.0)
            ring.append(Vector((cx + nx_d * ro, cy + ny_d * ro, cz + zo)))
        rings_u.append(ring)
    upper_teeth = create_loft_mesh("Mouth_Teeth_Upper", rings_u, True, True)
    upper_teeth.data.materials.append(mat_teeth)

    # 3. Deep dark burgundy inner mouth/throat lining following the EXACT sloped mouth opening from
    # upper teeth (y_upper_front + 0.034) down to lower teeth (y_bot_jaw + 0.016) and back into throat!
    # Concave center keeps front teeth & tongue 100% unobstructed in 正视图 while filling the open jaw notch
    # with lush dark maroon depth in 侧视图!
    y_bot_jaw = sample_actual_jaw_y(0.0, 0.784 * H, -0.228 * H)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=18, radius=1.0)
    cavity = bpy.context.active_object
    cavity.name = "Mouth_Cavity"
    for v in cavity.data.vertices:
        vx, vy, vz = v.co.x, v.co.y, v.co.z
        # Normalized vertical height t_z in [0..1] from lower lip to upper teeth
        tz = 0.5 * (vz + 1.0)
        # Slope forward as we go UP toward upper teeth (matching exact overhanging snout angle in 侧视图!)
        y_front_here = (y_bot_jaw + 0.018) * (1.0 - tz) + (y_upper_front + 0.036) * tz
        y_back_here  = y_bot_jaw + 0.088
        y_mid_here   = 0.5 * (y_front_here + y_back_here)
        y_rad_here   = 0.5 * (y_back_here - y_front_here)
        # Width narrows cleanly toward front so it NEVER pokes outside the yellow cheek rim or teeth!
        front_narrow = 1.0 - 0.14 * max(0.0, -vy)
        x_w = (mouth_w * 0.74) * (0.86 + 0.14 * vz) * front_narrow
        # Center front recesses back (+0.032m at vx=0) so tongue & lower teeth stay 100% in front in 正视图!
        front_bow = 0.032 * max(0.0, -vy) * (1.0 - vx * vx)
        z_top_lim = z_top_mid - 0.008
        z_bot_lim = z_bot_mid + 0.006
        z_mid_c = 0.5 * (z_top_lim + z_bot_lim)
        z_half_c = 0.5 * (z_top_lim - z_bot_lim)
        v.co = Vector((
            vx * x_w,
            y_mid_here + vy * y_rad_here + front_bow,
            z_mid_c + vz * z_half_c,
        ))
    cavity.data.update()
    set_smooth(cavity)
    cavity.data.materials.append(mat_throat)

    # 4. Crisp visible LOWER U-horseshoe white teeth arch + rosy lower gums + plush grooved rosy tongue!
    y_bf = y_bot_jaw + 0.011
    rings_l = []
    n_ul, n_vl, n_lt = 72, 12, 10
    for iu in range(n_ul + 1):
        u = (iu / n_ul) * 2.0 - 1.0
        ang = u * 1.24
        cx = math.sin(ang) * (mouth_w * 0.68)
        cy = y_bf + (1.0 - math.cos(ang)) * 0.060
        cz = z_bot_mid + 0.012 + 0.044 * (abs(u) ** 1.75)
        w_r = 0.0135 * (1.0 - 0.10 * (u * u))
        h_l = 0.0165 * (1.0 - 0.16 * (u * u))
        tph = abs(math.sin(0.5 * math.pi * n_lt * (u + 1.0)))
        fl_t = 0.0035 * ((1.0 - tph) ** 2.2)
        fl_r = 1.0 - 0.22 * ((1.0 - tph) ** 2.2)
        nx_d, ny_d = math.sin(ang), -math.cos(ang)
        ring = []
        for iv in range(n_vl):
            th = (iv / n_vl) * math.tau
            c_th, s_th = math.cos(th), math.sin(th)
            ro = math.copysign(abs(c_th) ** 0.50, c_th) * (0.5 * w_r) * fl_r
            zo = math.copysign(abs(s_th) ** 0.46, s_th) * (0.5 * h_l) - (fl_t * s_th if s_th > 0 else 0.0)
            ring.append(Vector((cx + nx_d * ro, cy + ny_d * ro, cz + zo)))
        rings_l.append(ring)
    lower_teeth = create_loft_mesh("Mouth_Teeth_Lower", rings_l, True, True)
    lower_teeth.data.materials.append(mat_teeth)

    lg_pts = [
        (math.sin(u * 1.24) * (mouth_w * 0.69), y_bf + (1.0 - math.cos(u * 1.24)) * 0.060 + 0.002, z_bot_mid + 0.004 + 0.044 * (abs(u) ** 1.75), 0.0075, 0.0065)
        for u in [(i / 18.0) * 2.0 - 1.0 for i in range(19)]
    ]
    lower_gums = build_tube_loft("Mouth_Gums_Lower", lg_pts, n_steps=18, n_seg=10)
    lower_gums.data.materials.append(mat_gums)

    # Warm rosy plush tongue curving cleanly inside the open mouth -> visible in BOTH 正视图 AND 侧视图!
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1.0)
    tongue = bpy.context.active_object
    tongue.name = "Mouth_Tongue"
    for v in tongue.data.vertices:
        vx, vy, vz = v.co.x, v.co.y, v.co.z
        taper = 1.0 + 0.14 * vy
        groove = -0.006 * math.exp(-(vx / 0.28) ** 2) * (1.0 - 0.35 * (vy * vy)) * vz if vz > 0 else 0.0
        v.co = Vector((
            vx * (mouth_w * 0.54) * taper,
            (y_bf + 0.028) + vy * 0.032,
            (z_bot_mid + 0.030) + vz * 0.025 + 0.016 * vy + groove,
        ))
    tongue.data.update()
    set_smooth(tongue)
    tongue.data.materials.append(mat_tongue)

    # Join mouth groups cleanly (Head group + Jaw group = only 2 meshes!)
    def join_group(objs, name):
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active
        res.name = name
        return res

    mouth_head = join_group([lip_rim, upper_teeth, cavity], "Mouth_Head")
    mouth_jaw  = join_group([lower_teeth, lower_gums, tongue], "Mouth_Jaw")
    return eye_crease_mask, mouth_dark_mask, mouth_head, mouth_jaw


# ---------------------------------------------------------------------------
# 5. Paint Studio Sunny Butter-Yellow Vertex Colors Matching 3-View Sheet!
# ---------------------------------------------------------------------------
def paint_body_and_arms(torso_obj, arm_l, arm_r, eye_mask, mouth_mask):
    # Rich, luminous warm sunny butter-yellow palette matching media_1798174309278_356afc03.jpg!
    c_crown = hex_to_rgba("#FFDC42")      # sunny warm butter-yellow crown
    c_body  = hex_to_rgba("#F6C328")      # rich golden butter-yellow body & arms
    c_warm  = hex_to_rgba("#E09D18")      # warm honey-amber lower belly & legs
    c_belly = hex_to_rgba("#EAD7B4")      # warm creamy-ivory oval belly patch (not chalk white!)
    c_br_mid = hex_to_rgba("#645A43")     # soft smoky olive-taupe wrist/ankle airbrush fade
    c_br_dk  = hex_to_rgba("#463F2E")     # matte olive-brown 5 fingers & 3-toed feet
    c_eye    = hex_to_rgba("#140A05")     # crisp jet-espresso squinting eye arcs
    c_mouth  = hex_to_rgba("#24080C")     # deep burgundy-black mouth interior

    # Build combined scene BVH for gentle studio ambient occlusion (gives authentic crease shadow under arms & fingers!)
    bm_all = bmesh.new()
    for o in (torso_obj, arm_l, arm_r):
        bm_all.from_mesh(o.data)
    bmesh.ops.triangulate(bm_all, faces=bm_all.faces)
    bvh = BVHTree.FromBMesh(bm_all)
    bm_all.free()

    ray_dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(12):
        y = 1.0 - (i / 11.0) * 0.90
        r = math.sqrt(max(0.0, 1.0 - y * y))
        th = golden * i
        ray_dirs.append(Vector((math.cos(th) * r, math.sin(th) * r, y)).normalized())

    def compute_ao(p, n):
        hits = 0
        org = p + n * 0.005
        for rd in ray_dirs:
            rd_use = (rd + n * 0.72).normalized() if rd.dot(n) < 0.05 else rd
            if bvh.ray_cast(org, rd_use, 0.24)[0] is not None:
                hits += 1
        return 1.0 - (hits / len(ray_dirs)) * 0.24

    def make_shared_clay_mat():
        m = bpy.data.materials.new("Mat_MilkFrog_Clay")
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.84
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.18
        return m

    shared_mat = make_shared_clay_mat()

    # Shared continuous wrist-to-hand gradient function so forearm & 5-finger hand match 100% seamlessly!
    def apply_wrist_tint(col, p):
        in_t = smoothstep(0.214 * H, 0.156 * H, abs(p.x))
        dk_t = smoothstep(0.168 * H, 0.088 * H, abs(p.x))
        hand_c = lerp_rgba(c_br_mid, c_br_dk, dk_t)
        return lerp_rgba(col, hand_c, in_t)

    # 1. Paint Torso + Legs + 3-Toed Feet + Welded Upper/Forearms
    mesh = torso_obj.data
    while len(mesh.color_attributes) > 0:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    vcol = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color_index = 0

    vcols = [None] * len(mesh.vertices)
    for vi, v in enumerate(mesh.vertices):
        p = v.co
        zn = p.z / H
        col = lerp_rgba(c_warm, c_body, smoothstep(0.14, 0.48, zn))
        col = lerp_rgba(col, c_crown, smoothstep(0.66, 0.96, zn))

        # Large clean soft-edged creamy-ivory oval belly ONLY on the central torso (NOT on forearms!)
        if p.y < 0.02 and abs(p.x) < 0.235 * H:
            y_surf = sample_belly_y(p.x, p.z)
            on_belly = smoothstep(0.022, 0.008, y_surf - p.y)
            bx = p.x / (0.212 * H)
            bz = (zn - 0.470) / 0.178
            if bz > 0:
                bz *= 1.05
            b_dist = math.sqrt(bx * bx + bz * bz)
            front_m = smoothstep(-0.02 * H, -0.14 * H, p.y)
            belly_m = (1.0 - smoothstep(0.84, 1.03, b_dist)) * front_m * on_belly
            col = lerp_rgba(col, c_belly, belly_m)

        # Seamless smoky olive-taupe wrist fade on welded forearm tips matching Hand5!
        if p.y < -0.17 * H and 0.37 < zn < 0.48 and 0.13 * H < abs(p.x) < 0.215 * H:
            y_surf = sample_belly_y(p.x, p.z)
            if (y_surf - p.y) > 0.012:
                col = apply_wrist_tint(col, p)

        # Smooth matte olive-taupe ankles & 3-toed feet (z_norm < 0.088!)
        if zn < 0.095:
            ft_m = 1.0 - smoothstep(0.044, 0.088, zn)
            ft_c = lerp_rgba(c_br_mid, c_br_dk, 1.0 - smoothstep(0.024, 0.058, zn))
            col = lerp_rgba(col, ft_c, ft_m)

        # Crisp squinting eyes & deep mouth interior
        if eye_mask[vi] > 0.01:
            col = lerp_rgba(col, c_eye, float(eye_mask[vi]))
        if mouth_mask[vi] > 0.01:
            col = lerp_rgba(col, c_mouth, float(mouth_mask[vi]))

        ao = compute_ao(p, v.normal)
        vcols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)

    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vcol.data[li].color = vcols[mesh.loops[li].vertex_index]
    mesh.materials.clear()
    mesh.materials.append(shared_mat)
    mesh.update()

    # 2. Paint Both 5-Finger Hands using the EXACT SAME continuous wrist-to-finger gradient!
    for arm_obj in (arm_l, arm_r):
        am = arm_obj.data
        while len(am.color_attributes) > 0:
            am.color_attributes.remove(am.color_attributes[0])
        avc = am.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        am.color_attributes.active_color_index = 0

        acols = [None] * len(am.vertices)
        for vi, v in enumerate(am.vertices):
            p = v.co
            zn = p.z / H
            col = lerp_rgba(c_warm, c_body, smoothstep(0.32, 0.58, zn))
            col = lerp_rgba(col, c_crown, smoothstep(0.66, 0.85, zn))
            col = apply_wrist_tint(col, p)

            ao = compute_ao(p, v.normal)
            acols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)

        for poly in am.polygons:
            for li in poly.loop_indices:
                avc.data[li].color = acols[am.loops[li].vertex_index]
        am.materials.clear()
        am.materials.append(shared_mat)
        am.update()


# ---------------------------------------------------------------------------
# 6. Clean Decimate + Subtle Zero-Distortion Rhythmic Belly-Laugh Rig & Animation
# ---------------------------------------------------------------------------
def decimate_preserve(obj, target_tris):
    cur_tris = len(obj.data.polygons) * 2
    if cur_tris <= target_tris:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    dec = obj.modifiers.new("DecOpt", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = max(0.015, min(1.0, target_tris / max(1, cur_tris)))
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="DecOpt")
    set_smooth(obj)


def build_rhythmic_laugh_rig(body_obj, mouth_head, mouth_jaw):
    """Add a clean subtle belly-laugh bounce armature right around the exact 3-view pose!
    Feet stay 100% locked flat on Z=0, belly/shoulders bounce rhythmically (ha-ha-ha!),
    head nods & tilts joyfully, and Jaw laughs open-close — ZERO crease or pinching distortion!
    """
    arm_data = bpy.data.armatures.new("MilkFrogLaugh_Rig_Data")
    rig = bpy.data.objects.new("MilkFrogLaugh_Rig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_b(name, head, tail, parent=None, connect=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    add_b("Root",   (0.0, 0.0, 0.0),          (0.0, 0.0, 0.14))
    add_b("Pelvis", (0.0, 0.0, 0.34 * H),     (0.0, 0.0, 0.50 * H), "Root")
    add_b("Belly",  (0.0, 0.0, 0.50 * H),     (0.0, -0.02 * H, 0.72 * H), "Pelvis", True)
    add_b("Head",   (0.0, -0.02 * H, 0.72 * H), (0.0, -0.12 * H, 0.98 * H), "Belly", True)
    add_b("Jaw",    (0.0, -0.14 * H, 0.81 * H), (0.0, -0.26 * H, 0.79 * H), "Head", False)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Parent mouth groups to Head & Jaw
    def parent_bone(obj, bname):
        bpy.context.view_layer.update()
        wm = obj.matrix_world.copy()
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = bname
        obj.matrix_world = wm

    parent_bone(mouth_head, "Head")
    parent_bone(mouth_jaw, "Jaw")

    # Skin body cleanly: feet (z < 0.08H) pinned 100% to Root -> ZERO foot slip!
    # Legs smoothly blend Root -> Pelvis; Belly/Arms smoothly follow Belly; Head smoothly follows Head!
    body_obj.parent = rig
    am = body_obj.modifiers.new("Armature", "ARMATURE")
    am.object = rig

    vgs = {bn: body_obj.vertex_groups.new(name=bn) for bn in ("Root", "Pelvis", "Belly", "Head", "Jaw")}
    for vi, v in enumerate(body_obj.data.vertices):
        p = v.co
        zn = p.z / H
        if zn < 0.065:
            w = {"Root": 1.0}
        elif zn < 0.34:
            t = smoothstep(0.065, 0.33, zn)
            w = {"Root": 1.0 - t, "Pelvis": t}
        else:
            w_pel = math.exp(-(((zn - 0.36) / 0.16) ** 2))
            w_bel = math.exp(-(((zn - 0.56) / 0.18) ** 2))
            w_hd  = math.exp(-(((zn - 0.88) / 0.16) ** 2)) * smoothstep(0.68, 0.80, zn)
            w = {"Pelvis": w_pel, "Belly": w_bel, "Head": w_hd}
            if 0.75 < zn < 0.835 and abs(p.x) < 0.13 and p.y < -0.16 * H:
                w["Jaw"] = smoothstep(0.835, 0.795, zn) * 0.65

        items = sorted([(k, val) for k, val in w.items() if val > 1e-4], key=lambda kv: -kv[1])[:4]
        tot = sum(val for _, val in items)
        for bn, val in items:
            vgs[bn].add([vi], val / tot, "REPLACE")

    # 48-frame (1.6s @ 30fps) joyful rhythmic "HA-HA-HA!" belly-laugh bounce!
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 48

    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    action = bpy.data.actions.new(name="BellyLaugh")
    rig.animation_data_create()
    rig.animation_data.action = action
    pb = rig.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"

    # Determine forward pitch sign on Belly bone
    bmat = rig.data.bones["Belly"].matrix_local.to_3x3()
    fwd_sign = 1.0 if (bmat @ Euler((math.radians(20.0), 0, 0), "XYZ").to_matrix() @ Vector((0, 1, 0))).y < 0 else -1.0

    # Keyframes: rhythmic laughing chuckles + playful side-to-side head tilt (neutral frame 1 for crisp 3-view!)
    # (frame, pel_dz, belly_pitch, belly_scale_xz, head_pitch, head_roll, jaw_open)
    kfs = [
        (1,   0.000,  0.0, 1.00,   0.0,  0.0,  0.0),
        (6,  -0.032,  5.5, 1.04,   5.0, -6.5,  6.5),
        (12,  0.006, -1.5, 0.98,  -5.5, -2.5, -2.5),
        (18, -0.038,  7.0, 1.05,   6.5, -7.5,  7.5),
        (24,  0.004, -1.0, 0.99,  -4.5, -2.0, -1.5),
        (30, -0.044,  8.5, 1.06,   8.0,  3.5,  8.5),
        (36,  0.008, -2.5, 0.98,  -7.5,  5.0, -2.0),
        (42, -0.028,  5.0, 1.04,   4.5, -2.5,  6.0),
        (49,  0.000,  0.0, 1.00,   0.0,  0.0,  0.0),
    ]
    for fr, dz, bp, bsc, hp, hroll, jw in kfs:
        pb["Pelvis"].location = Vector((0.0, 0.0, dz))
        pb["Pelvis"].keyframe_insert("location", frame=fr)

        pb["Belly"].rotation_euler = Euler((math.radians(fwd_sign * bp), 0.0, 0.0), "XYZ")
        pb["Belly"].scale = Vector((bsc, 1.0 / math.sqrt(bsc), bsc))
        pb["Belly"].keyframe_insert("rotation_euler", frame=fr)
        pb["Belly"].keyframe_insert("scale", frame=fr)

        pb["Head"].rotation_euler = Euler((math.radians(fwd_sign * hp), math.radians(hroll * 0.4), math.radians(hroll)), "XYZ")
        pb["Head"].keyframe_insert("rotation_euler", frame=fr)

        pb["Jaw"].rotation_euler = Euler((math.radians(fwd_sign * jw), 0.0, 0.0), "XYZ")
        pb["Jaw"].keyframe_insert("rotation_euler", frame=fr)

    for fc in action.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"

    bpy.ops.object.mode_set(mode="OBJECT")
    scene.frame_set(1)
    bpy.context.view_layer.update()
    return rig


# ---------------------------------------------------------------------------
# 7. Render Orthographic 3-View Verification Sheet (正视图 / 侧视图 / 背视图!)
# ---------------------------------------------------------------------------
def render_3view_sheet():
    scene = bpy.context.scene
    scene.frame_set(1)
    bpy.context.view_layer.update()

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.use_nodes = False
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("W3V")
    scene.world = world
    world.use_nodes = True
    wnt = world.node_tree
    wnt.nodes.clear()
    out_w = wnt.nodes.new("ShaderNodeOutputWorld")
    mix_w = wnt.nodes.new("ShaderNodeMixShader")
    lp_w = wnt.nodes.new("ShaderNodeLightPath")
    bg_lit = wnt.nodes.new("ShaderNodeBackground")
    bg_lit.inputs["Color"].default_value = (1.0, 0.99, 0.97, 1.0)
    bg_lit.inputs["Strength"].default_value = 0.42
    bg_cam = wnt.nodes.new("ShaderNodeBackground")
    bg_cam.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bg_cam.inputs["Strength"].default_value = 3.2
    wnt.links.new(lp_w.outputs["Is Camera Ray"], mix_w.inputs["Fac"])
    wnt.links.new(bg_lit.outputs["Background"], mix_w.inputs[1])
    wnt.links.new(bg_cam.outputs["Background"], mix_w.inputs[2])
    wnt.links.new(mix_w.outputs["Shader"], out_w.inputs["Surface"])

    def add_area(name, loc, tgt, energy, size):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(tgt) - lo.location).to_track_quat("-Z", "Y").to_euler()

    add_area("Key",  (2.2, -3.2, 2.6), (0.0, 0.0, 0.68), 185.0, 2.4)
    add_area("Fill", (-2.4, -2.2, 1.6), (0.0, 0.0, 0.68), 85.0,  2.8)
    add_area("Back", (0.2,  3.2, 2.2), (0.0, 0.0, 0.70), 135.0, 2.4)

    cam_d = bpy.data.cameras.new("OrthoCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 1.62
    cam = bpy.data.objects.new("OrthoCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x = 460
    scene.render.resolution_y = 620

    views = [
        ("front", (0.0, -3.5, 0.69), (0.0, 0.0, 0.69)),
        ("side",  (3.5,  0.0, 0.69), (0.0, 0.0, 0.69)),  # facing LEFT matching 侧视图 of reference sheet!
        ("back",  (0.0,  3.5, 0.69), (0.0, 0.0, 0.69)),
    ]
    paths = []
    for tag, loc, tgt in views:
        cam.location = Vector(loc)
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = f"/tmp/mf_v3_{tag}.png"
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)

    imgs = [bpy.data.images.load(p) for p in paths]
    w, h = imgs[0].size[0], imgs[0].size[1]
    sheet = bpy.data.images.new("Sheet3V", width=w * 3, height=h, alpha=False)
    buf = np.ones((h, w * 3, 4), dtype=np.float32)
    for idx, im in enumerate(imgs):
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        buf[:, idx * w:(idx + 1) * w, :] = arr
        bpy.data.images.remove(im)
    sheet.pixels[:] = buf.ravel()
    sheet.filepath_raw = OUT_3VIEW
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # 1. Build Torso+Head (with true 3D Boolean open-mouth carving!) + Legs + 3-Toed Feet + Seamless Arms!
    torso = build_torso_head_loft()
    mouth_cutter = build_3d_mouth_cutter()
    # Snapshot mouth_cutter BVH BEFORE removing it so we can paint 100% of carved mouth concavity dark maroon!
    bm_cut = bmesh.new()
    bm_cut.from_mesh(mouth_cutter.data)
    bmesh.ops.triangulate(bm_cut, faces=bm_cut.faces)
    cutter_bvh = BVHTree.FromBMesh(bm_cut)
    bm_cut.free()

    bpy.ops.object.select_all(action="DESELECT")
    torso.select_set(True)
    bpy.context.view_layer.objects.active = torso
    bm_mod = torso.modifiers.new("BoolMouth", "BOOLEAN")
    bm_mod.operation = "DIFFERENCE"
    bm_mod.solver = "EXACT"
    bm_mod.object = mouth_cutter
    bpy.ops.object.modifier_apply(modifier="BoolMouth")
    bpy.data.objects.remove(mouth_cutter, do_unlink=True)

    leg_l = build_leg("L", +1.0)
    leg_r = build_leg("R", -1.0)
    foot_l = build_3toed_foot("L", +1.0)
    foot_r = build_3toed_foot("R", -1.0)
    arm_weld_l = build_arm_tube_for_torso_weld("L", +1.0)
    arm_weld_r = build_arm_tube_for_torso_weld("R", -1.0)

    torso_parts = [torso, leg_l, leg_r, arm_weld_l, arm_weld_r] + foot_l + foot_r
    bpy.ops.object.select_all(action="DESELECT")
    for o in torso_parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = torso
    bpy.ops.object.join()
    torso_obj = bpy.context.view_layer.objects.active
    torso_obj.name = "MilkFrog_Torso"

    rem = torso_obj.modifiers.new("RemeshTorso", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = 0.0052
    rem.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="RemeshTorso")

    sm = torso_obj.modifiers.new("SmoothTorso", "SMOOTH")
    sm.factor = 0.50
    sm.iterations = 5
    bpy.ops.object.modifier_apply(modifier="SmoothTorso")

    # Lock flat bottom of 3-toed feet precisely onto Z = 0.0 (and keep min_z offset for cutter BVH alignment!)
    min_z = min(v.co.z for v in torso_obj.data.vertices)
    for v in torso_obj.data.vertices:
        v.co.z -= min_z
        if v.co.z < 0.006:
            v.co.z = 0.0
    torso_obj.data.update()

    # 2. Build both crisp 5-finger olive-taupe Hands (remeshed separately at 0.0044m -> ZERO finger fusion!)
    arm_l = build_5finger_hand("L", +1.0)
    arm_r = build_5finger_hand("R", -1.0)

    # 3. Sculpt squinting eyes + exact BVH mouth cavity painting + flush interior teeth/tongue!
    eye_mask, mouth_mask, mouth_head, mouth_jaw = sculpt_laughing_face_and_mouth(torso_obj, cutter_bvh)

    # 4. Paint studio butter-yellow + cream belly + olive-taupe hands/feet vertex colors & AO!
    paint_body_and_arms(torso_obj, arm_l, arm_r, eye_mask, mouth_mask)

    # 5. Cleanly decimate torso & hands preserving razor-smooth silhouette, face & 5 fingers!
    decimate_preserve(torso_obj, 7600)
    decimate_preserve(arm_l, 1500)
    decimate_preserve(arm_r, 1500)
    decimate_preserve(mouth_head, 1600)
    decimate_preserve(mouth_jaw, 1500)

    # Join torso + both arms into 1 clean body mesh (sharing Mat_MilkFrog_Clay & single Col vertex color!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (torso_obj, arm_l, arm_r):
        o.select_set(True)
    bpy.context.view_layer.objects.active = torso_obj
    bpy.ops.object.join()
    body_obj = bpy.context.view_layer.objects.active
    body_obj.name = "MilkFrog_Laugh_Body"
    set_smooth(body_obj)

    # 6. Build zero-distortion rhythmic belly-laugh bounce rig & 48-frame loop!
    rig = build_rhythmic_laugh_rig(body_obj, mouth_head, mouth_jaw)

    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    # 7. Render exact 3-view orthographic sheet (正视图 / 侧视图 / 背视图) for visual comparison!
    render_3view_sheet()

    # 8. Scale cleanly to match idle milk_frog.glb (0.62 * 1.44 = 0.893m => 0.65 * 1.38 = 0.897m!) & export GLB!
    rig.scale = (0.65, 0.65, 0.65)
    rig.location = (0.0, 0.0, 0.0)
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in (rig, body_obj, mouth_head, mouth_jaw):
        o.select_set(True)
    bpy.context.view_layer.objects.active = rig

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_skins=True,
        export_materials="EXPORT",
        export_vertex_color="ACTIVE",
    )

    print(
        f"[BUILD_LAUGH_V3] OK | body_polys={len(body_obj.data.polygons)} "
        f"mouth_h={len(mouth_head.data.polygons)} mouth_j={len(mouth_jaw.data.polygons)} "
        f"glb={os.path.getsize(OUT_GLB) // 1024}KB"
    )


if __name__ == "__main__":
    main()

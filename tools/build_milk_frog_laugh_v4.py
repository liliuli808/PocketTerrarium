"""Build Milk Frog Laugh pose v4 (milk_frog_laugh.glb) matching the user's reference picture:
  - Wide horse-stance squat with knees pushed outward, feet planted flat on Z=0
  - Viewer-LEFT arm (creature's right, -X) stretched out to the side with an open palm & fanned fingers
  - Viewer-RIGHT arm (creature's left, +X) bent with its hand resting on the cream belly
  - Round wide-open eyes: pale cream sclera ring + bright green iris + black pupil (slightly mischievous side-eye)
  - Simple closed-mouth thin smile line (no open mouth / teeth / tongue)
  - BellyLaugh 48-frame 1.6s looping skeletal animation: joyful bounce + head tilt, feet locked flat.
"""

import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

TOOLS_DIR = "/home/jichi/PocketTerrarium/tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)
sys.path.insert(0, "/home/jichi/tools/yellow_buddy_blender")

from build_milk_frog_laugh_v3 import (
    H,
    build_tube_loft,
    build_torso_head_loft,
    sample_belly_y,
    build_arm_tube_for_torso_weld,
    build_5finger_hand,
    build_3toed_foot,
    decimate_preserve,
)
from build_yellow_buddy import (
    PCHIP,
    create_loft_mesh,
    hex_to_rgba,
    lerp_rgba,
    make_material,
    set_smooth,
    smoothstep,
)

OUT_GLB = "/home/jichi/PocketTerrarium/assets/models/milk_frog_laugh.glb"
SCRATCH = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch"
OUT_SHEET = f"{SCRATCH}/milk_frog_laugh_v4_views.png"
OUT_BLEND = f"{SCRATCH}/milk_frog_laugh_v4.blend"

# ---------------------------------------------------------------------------
# Key pose landmarks (normalized by H; +X = viewer right, -Y = forward/front)
# ---------------------------------------------------------------------------
FOOT_CENTER_X = 0.305   # foot center offset from midline (horse stance)
RAISED_ARM_WRIST = Vector((-0.490 * H, -0.055 * H, 0.650 * H))
RAISED_HAND_PALM = Vector((-0.545 * H, -0.068 * H, 0.690 * H))

# Face landmarks
EYE_X = 0.062 * H
EYE_Z = 0.922 * H
MOUTH_HALF_W = 0.056 * H
MOUTH_Z0 = 0.862 * H
MOUTH_CURVE = 0.0082 * H


# ---------------------------------------------------------------------------
# 1. Wide Horse-Stance Bent Legs + Outward-Rotated 3-Toed Feet
# ---------------------------------------------------------------------------
def build_squat_leg(side, sx):
    """Bent frog thigh sweeping outward to a clear lateral knee, then shin curving
    down into the wide-planted ankle (horse stance)."""
    pts = [
        (sx * 0.100 * H, +0.006 * H, 0.348 * H, 0.082 * H, 0.094 * H),  # buried hip
        (sx * 0.168 * H, -0.004 * H, 0.302 * H, 0.080 * H, 0.090 * H),
        (sx * 0.242 * H, -0.018 * H, 0.246 * H, 0.076 * H, 0.084 * H),
        (sx * 0.306 * H, -0.026 * H, 0.182 * H, 0.074 * H, 0.078 * H),  # bent outer knee
        (sx * 0.312 * H, -0.010 * H, 0.118 * H, 0.058 * H, 0.062 * H),  # shin
        (sx * 0.300 * H, +0.006 * H, 0.058 * H, 0.044 * H, 0.048 * H),  # ankle
        (sx * 0.300 * H, +0.012 * H, 0.028 * H, 0.040 * H, 0.046 * H),  # into heel
    ]
    return build_tube_loft(f"Leg_{side}", pts, n_steps=34, n_seg=26)


def build_squat_foot(side, sx):
    """Reuse the chunky 3-toed foot, then swing it outward and plant it at the wide stance position."""
    parts = build_3toed_foot(side, sx)
    pivot = Vector((sx * 0.190 * H, 0.020 * H, 0.0))
    ang = math.radians(13.0) * sx
    rot = Matrix.Rotation(ang, 3, "Z")
    # After rotation, move so ankle collar sits right under ankle x = sx * 0.300H
    ankle_ref = Vector((sx * 0.158 * H, 0.028 * H, 0.0))
    moved = pivot + rot @ (ankle_ref - pivot)
    delta = Vector((sx * 0.300 * H - moved.x, 0.006 * H - moved.y, 0.0))
    foot_scale = 1.14
    for o in parts:
        for v in o.data.vertices:
            rel = Vector((v.co.x, v.co.y, 0.0)) - pivot
            rel = rot @ rel * foot_scale
            v.co = Vector((pivot.x + rel.x + delta.x, pivot.y + rel.y + delta.y, v.co.z))
        o.data.update()
    return parts


# ---------------------------------------------------------------------------
# 2. Raised Open-Palm Arm (-X side / viewer left)
# ---------------------------------------------------------------------------
def build_raised_arm_weld(sx=-1.0):
    W = RAISED_ARM_WRIST
    pts = [
        (sx * 0.112 * H, +0.012 * H, 0.706 * H, 0.058 * H, 0.068 * H),  # buried shoulder
        (sx * 0.190 * H, -0.002 * H, 0.676 * H, 0.060 * H, 0.064 * H),
        (sx * 0.268 * H, -0.012 * H, 0.640 * H, 0.058 * H, 0.058 * H),  # upper arm
        (sx * 0.345 * H, -0.028 * H, 0.598 * H, 0.052 * H, 0.052 * H),  # elbow
        (sx * 0.420 * H, -0.042 * H, 0.612 * H, 0.044 * H, 0.042 * H),  # forearm
        (W.x, W.y, W.z, 0.036 * H, 0.030 * H),                          # wrist
    ]
    return build_tube_loft("ArmWeld_R", pts, n_steps=38, n_seg=24)


def build_open_hand(sx=-1.0):
    """Open mitten-like hand with palm facing forward (-Y) and 5 stubby fingers fanned up/outward."""
    outward = Vector((sx, 0.0, 0.0))
    inward = -outward
    up = Vector((0.0, 0.0, 1.0))
    fwd = Vector((0.0, -1.0, 0.0))
    P = RAISED_HAND_PALM
    W = RAISED_ARM_WRIST
    parts = []

    # Wrist stub bridging forearm -> palm
    mid = W.lerp(P, 0.55)
    parts.append(build_tube_loft(
        "Hand_R_Wrist",
        [
            (W.x, W.y, W.z, 0.040 * H, 0.034 * H),
            (mid.x, mid.y, mid.z, 0.042 * H, 0.030 * H),
            (P.x, P.y, P.z, 0.042 * H, 0.028 * H),
        ],
        n_steps=12, n_seg=16,
    ))

    # Flattened palm ellipsoid (facing -Y)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1.0, location=P)
    palm = bpy.context.active_object
    palm.name = "Hand_R_Palm"
    palm.scale = (0.047 * H, 0.022 * H, 0.052 * H)
    parts.append(palm)

    fingers = [
        # name, base, direction, length, base radius, tip radius
        ("Thumb",  P + inward * (0.033 * H) + up * (0.020 * H) + fwd * (0.002 * H),
         (inward * 0.56 + up * 0.83).normalized(), 0.062 * H, 0.0210 * H, 0.0160 * H),
        ("Index",  P + inward * (0.015 * H) + up * (0.040 * H) + fwd * (0.001 * H),
         (inward * 0.06 + up * 0.998).normalized(), 0.072 * H, 0.0195 * H, 0.0150 * H),
        ("Middle", P + up * (0.046 * H),
         (outward * 0.27 + up * 0.96).normalized(), 0.080 * H, 0.0200 * H, 0.0152 * H),
        ("Ring",   P + outward * (0.018 * H) + up * (0.040 * H),
         (outward * 0.58 + up * 0.81).normalized(), 0.075 * H, 0.0192 * H, 0.0146 * H),
        ("Pinky",  P + outward * (0.033 * H) + up * (0.030 * H),
         (outward * 0.85 + up * 0.53).normalized(), 0.063 * H, 0.0180 * H, 0.0136 * H),
    ]
    for fname, base, d, length, r0, r1 in fingers:
        pts = []
        for t in (0.0, 0.35, 0.72, 1.0):
            c = base + d * (length * t) + fwd * (0.011 * H * t * t)
            r = r1 + (r0 - r1) * (1.0 - t * t)
            pts.append((c.x, c.y, c.z, r, r * 0.86))
        parts.append(build_tube_loft(f"Hand_R_{fname}", pts, n_steps=14, n_seg=12))

    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    hand_obj = bpy.context.view_layer.objects.active
    hand_obj.name = "Hand5_R"
    hand_obj.scale = (1.0, 1.0, 1.0)

    rem = hand_obj.modifiers.new("RemeshHandR", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = 0.0044
    rem.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="RemeshHandR")

    sm = hand_obj.modifiers.new("SmoothHandR", "SMOOTH")
    sm.factor = 0.50
    sm.iterations = 4
    bpy.ops.object.modifier_apply(modifier="SmoothHandR")
    set_smooth(hand_obj)
    return hand_obj


# ---------------------------------------------------------------------------
# 3. Closed Smile: Subtle Crease Sculpt + Crisp Thin Dark Smile Line
# ---------------------------------------------------------------------------
def _smile_z(x):
    u = max(-1.0, min(1.0, x / MOUTH_HALF_W))
    return MOUTH_Z0 + MOUTH_CURVE * (u * u)


def sculpt_smile_crease(torso_obj):
    mesh = torso_obj.data
    mesh.update()
    for v in mesh.vertices:
        co = v.co
        x, y, z = co.x, co.y, co.z
        if y > -0.10 * H or abs(x) > MOUTH_HALF_W * 1.45 or abs(z - MOUTH_Z0) > 0.028 * H:
            continue
        u = max(-1.0, min(1.0, x / MOUTH_HALF_W))
        z_arc = _smile_z(x)
        dx_end = max(0.0, abs(x) - MOUTH_HALF_W)
        dz = z - z_arc
        corner_fade = max(0.0, 1.0 - 0.55 * u * u)
        sigma_z = (0.0032 * H) * (0.65 + 0.35 * corner_fade)
        end_fade = math.exp(-((dx_end / (0.0045 * H)) ** 2))
        crease = math.exp(-((dz / sigma_z) ** 2)) * end_fade * (0.40 + 0.60 * corner_fade)
        if crease > 1e-4:
            co.y += crease * (0.0040 * H)
        if abs(x) < MOUTH_HALF_W * 1.15:
            lip_x = math.exp(-((u / 0.95) ** 4))
            up_lip = math.exp(-(((dz - 0.0062 * H) / (0.0048 * H)) ** 2))
            lo_lip = math.exp(-(((dz + 0.0072 * H) / (0.0052 * H)) ** 2))
            co.y -= lip_x * (0.0013 * H * up_lip + 0.0008 * H * lo_lip)
    mesh.update()


def build_smile_line(torso_obj):
    """Thin dark-brown smile stroke hugging the actual sculpted face surface."""
    mat_line = make_material("Mat_MF_SmileLine", "#2E1C10", roughness=0.52, specular=0.16)
    pts = []
    n = 29
    for i in range(n):
        u = (i / (n - 1)) * 2.0 - 1.0
        x = u * MOUTH_HALF_W * 0.985
        z = _smile_z(x)
        ok, hit, nrm, _ = torso_obj.ray_cast(Vector((x, -1.5, z)), Vector((0.0, 1.0, 0.0)))
        y = (hit.y if ok else -0.27 * H) - 0.0014 * H
        taper = max(0.38, 1.0 - 0.42 * (u * u))
        end_t = 1.0 - 0.45 * (abs(u) ** 6)
        r = 0.0037 * H * taper * end_t
        pts.append((x, y, z, r, r * 0.85))
    line = build_tube_loft("Mouth_SmileLine", pts, n_steps=34, n_seg=10)
    line.data.materials.append(mat_line)
    return line


# ---------------------------------------------------------------------------
# 4. Round Wide-Open Green Eyes (cream sclera ring + green iris + black pupil)
# ---------------------------------------------------------------------------
def build_eyes(body_obj):
    mat_sclera = make_material("Mat_Eye_Sclera", "#F3EDC6", roughness=0.34, coat=0.10, coat_rough=0.20, specular=0.24)
    mat_iris = make_material("Mat_Eye_Iris", "#7DB844", roughness=0.28, subsurface=0.03,
                             coat=0.18, coat_rough=0.18, specular=0.26, use_vcol="Color")
    mat_pupil = make_material("Mat_Eye_Pupil", "#040505", roughness=0.26, coat=0.10, coat_rough=0.22, specular=0.14)

    c_iris_hi = hex_to_rgba("#9CD856")
    c_iris_mid = hex_to_rgba("#76B23C")
    c_iris_rim = hex_to_rgba("#3F6A1E")

    eye_objs = []
    for side_name, sx in (("L", 1.0), ("R", -1.0)):
        origin = Vector((sx * EYE_X, -1.5, EYE_Z))
        ok, hit, nrm, _ = body_obj.ray_cast(origin, Vector((0.0, 1.0, 0.0)))
        if not ok:
            hit = Vector((sx * EYE_X, -0.28 * H, EYE_Z))
            nrm = Vector((sx * 0.45, -0.89, 0.05))
        nrm = nrm.normalized()
        fwd = nrm.lerp(Vector((sx * 0.42, -0.90, 0.06)).normalized(), 0.18).normalized()
        rot_e = fwd.to_track_quat("Z", "Y").to_euler()
        world_up = Vector((0.0, 0.0, 1.0))
        right_v = fwd.cross(world_up).normalized()
        up_v = right_v.cross(fwd).normalized()

        # 1) Pale cream sclera ring dome (slightly embedded so it sits flush on the face)
        sclera_loc = hit - fwd * (0.0018 * H)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=sclera_loc)
        sclera = bpy.context.active_object
        sclera.name = f"Eye_Sclera_{side_name}"
        sclera.scale = (0.0405 * H, 0.0430 * H, 0.0100 * H)
        sclera.rotation_euler = rot_e
        set_smooth(sclera)
        sclera.data.materials.append(mat_sclera)
        eye_objs.append(sclera)

        # 2) Bright green iris lens with radial vertex-color gradient
        iris_loc = hit + fwd * (0.0012 * H)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=iris_loc)
        iris = bpy.context.active_object
        iris.name = f"Eye_Iris_{side_name}"
        iris.scale = (0.0300 * H, 0.0325 * H, 0.0082 * H)
        iris.rotation_euler = rot_e
        set_smooth(iris)
        iris.data.materials.append(mat_iris)
        vcol = iris.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
        for i, v in enumerate(iris.data.vertices):
            r = math.hypot(v.co.x, v.co.y)
            limbus = smoothstep(0.62, 0.98, r)
            upper_glow = smoothstep(-0.35, 0.70, v.co.y) * (1.0 - limbus * 0.7)
            col = lerp_rgba(c_iris_mid, c_iris_hi, upper_glow * 0.72)
            col = lerp_rgba(col, c_iris_rim, limbus * 0.85)
            vcol.data[i].color = col
        eye_objs.append(iris)

        # 3) Jet-black pupil, shifted slightly toward viewer-left & up for a cheeky side-eye
        gaze_shift = Vector((-0.0030 * H, 0.0, 0.0012 * H))
        pupil_center = iris_loc + fwd * (0.0056 * H) + gaze_shift
        bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=12, radius=1.0, location=pupil_center)
        pupil = bpy.context.active_object
        pupil.name = f"Eye_Pupil_{side_name}"
        pupil.scale = (0.0185 * H, 0.0205 * H, 0.0048 * H)
        pupil.rotation_euler = rot_e
        set_smooth(pupil)
        pupil.data.materials.append(mat_pupil)
        eye_objs.append(pupil)

    return eye_objs


# ---------------------------------------------------------------------------
# 5. Paint Sunny Butter-Yellow body + cream belly + olive hands/feet
# ---------------------------------------------------------------------------
def paint_body_and_hands(torso_obj, arm_l, arm_r):
    c_crown = hex_to_rgba("#FFDC42")
    c_body = hex_to_rgba("#F6C328")
    c_warm = hex_to_rgba("#E09D18")
    c_belly = hex_to_rgba("#EAD7B4")
    c_br_mid = hex_to_rgba("#645A43")
    c_br_dk = hex_to_rgba("#463F2E")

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

    mat = bpy.data.materials.new("Mat_MilkFrog_Clay")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.84
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18

    def apply_belly_hand_tint(col, p):
        in_t = smoothstep(0.214 * H, 0.156 * H, abs(p.x))
        dk_t = smoothstep(0.168 * H, 0.088 * H, abs(p.x))
        hand_c = lerp_rgba(c_br_mid, c_br_dk, dk_t)
        return lerp_rgba(col, hand_c, in_t)

    W = RAISED_ARM_WRIST

    def apply_raised_wrist_tint(col, p):
        d = (p - W).length
        fade = 1.0 - smoothstep(0.030 * H, 0.105 * H, d)
        if fade <= 0.001:
            return col
        return lerp_rgba(col, c_br_mid, fade)

    # ---- Body mesh ----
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

        # Creamy oval belly patch (front torso only)
        if p.y < 0.02 and abs(p.x) < 0.225 * H:
            y_surf = sample_belly_y(p.x, p.z)
            on_belly = smoothstep(0.022, 0.008, y_surf - p.y)
            bx = p.x / (0.205 * H)
            bz = (zn - 0.475) / 0.185
            if bz > 0:
                bz *= 1.04
            b_dist = math.sqrt(bx * bx + bz * bz)
            front_m = smoothstep(-0.02 * H, -0.14 * H, p.y)
            belly_m = (1.0 - smoothstep(0.84, 1.03, b_dist)) * front_m * on_belly
            col = lerp_rgba(col, c_belly, belly_m)

        # Belly hand (+X) wrist fade on welded forearm tip
        if p.y < -0.17 * H and 0.37 < zn < 0.48 and 0.13 * H < p.x < 0.215 * H:
            y_surf = sample_belly_y(p.x, p.z)
            if (y_surf - p.y) > 0.012:
                col = apply_belly_hand_tint(col, p)

        # Raised arm (-X) wrist fade toward the open hand
        if p.x < -0.355 * H and 0.50 * H < p.z < 0.80 * H:
            col = apply_raised_wrist_tint(col, p)

        # Matte olive-brown ankles & 3-toed feet
        if zn < 0.095:
            ft_m = 1.0 - smoothstep(0.044, 0.088, zn)
            ft_c = lerp_rgba(c_br_mid, c_br_dk, 1.0 - smoothstep(0.024, 0.058, zn))
            col = lerp_rgba(col, ft_c, ft_m)

        ao = compute_ao(p, v.normal)
        vcols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)

    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vcol.data[li].color = vcols[mesh.loops[li].vertex_index]
    mesh.materials.clear()
    mesh.materials.append(mat)
    mesh.update()

    # ---- Belly hand (+X): continuous wrist-to-finger gradient ----
    for arm_obj in (arm_l,):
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
            col = apply_belly_hand_tint(col, p)
            ao = compute_ao(p, v.normal)
            acols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)
        for poly in am.polygons:
            for li in poly.loop_indices:
                avc.data[li].color = acols[am.loops[li].vertex_index]
        am.materials.clear()
        am.materials.append(mat)
        am.update()

    # ---- Raised open hand (-X): olive-brown gradient from wrist to fingertips ----
    am = arm_r.data
    while len(am.color_attributes) > 0:
        am.color_attributes.remove(am.color_attributes[0])
    avc = am.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    am.color_attributes.active_color_index = 0
    acols = [None] * len(am.vertices)
    for vi, v in enumerate(am.vertices):
        p = v.co
        d = (p - W).length
        col = lerp_rgba(c_br_mid, c_br_dk, smoothstep(0.035 * H, 0.150 * H, d))
        ao = compute_ao(p, v.normal)
        acols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)
    for poly in am.polygons:
        for li in poly.loop_indices:
            avc.data[li].color = acols[am.loops[li].vertex_index]
    am.materials.clear()
    am.materials.append(mat)
    am.update()


# ---------------------------------------------------------------------------
# 6. Rig + BellyLaugh loop animation (feet locked, joyful bounce & head tilt)
# ---------------------------------------------------------------------------
def build_rig(body_obj, head_children):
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

    add_b("Root",   (0.0, 0.0, 0.0),                  (0.0, 0.0, 0.14))
    add_b("Pelvis", (0.0, 0.0, 0.34 * H),             (0.0, 0.0, 0.50 * H), "Root")
    add_b("Belly",  (0.0, 0.0, 0.50 * H),             (0.0, -0.02 * H, 0.72 * H), "Pelvis", True)
    add_b("Head",   (0.0, -0.02 * H, 0.72 * H),       (0.0, -0.12 * H, 0.98 * H), "Belly", True)
    bpy.ops.object.mode_set(mode="OBJECT")

    def parent_bone(obj, bname):
        bpy.context.view_layer.update()
        wm = obj.matrix_world.copy()
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = bname
        obj.matrix_world = wm

    for obj in head_children:
        parent_bone(obj, "Head")

    body_obj.parent = rig
    am = body_obj.modifiers.new("Armature", "ARMATURE")
    am.object = rig

    vgs = {bn: body_obj.vertex_groups.new(name=bn) for bn in ("Root", "Pelvis", "Belly", "Head")}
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
            w_hd = math.exp(-(((zn - 0.88) / 0.16) ** 2)) * smoothstep(0.68, 0.80, zn)
            w = {"Pelvis": w_pel, "Belly": w_bel, "Head": w_hd}

        items = sorted([(k, val) for k, val in w.items() if val > 1e-4], key=lambda kv: -kv[1])[:4]
        tot = sum(val for _, val in items)
        for bn, val in items:
            vgs[bn].add([vi], val / tot, "REPLACE")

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

    bmat = rig.data.bones["Belly"].matrix_local.to_3x3()
    fwd_sign = 1.0 if (bmat @ Euler((math.radians(20.0), 0, 0), "XYZ").to_matrix() @ Vector((0, 1, 0))).y < 0 else -1.0

    # (frame, pel_dz, belly_pitch, belly_roll, belly_scale_xz, head_pitch, head_roll)
    kfs = [
        (1,   0.000,  0.0,  0.0, 1.00,   0.0,  0.0),
        (6,  -0.026,  5.5,  2.5, 1.035,  5.0, -6.5),
        (12,  0.005, -1.5, -1.5, 0.985, -5.0, -2.5),
        (18, -0.030,  7.0,  3.5, 1.045,  6.5, -7.5),
        (24,  0.004, -1.0, -1.0, 0.990, -4.5, -2.0),
        (30, -0.034,  8.5,  2.5, 1.050,  8.0,  3.5),
        (36,  0.006, -2.5, -2.0, 0.985, -7.0,  5.0),
        (42, -0.022,  5.0, -1.0, 1.030,  4.5, -2.5),
        (49,  0.000,  0.0,  0.0, 1.00,   0.0,  0.0),
    ]
    for fr, dz, bp, broll, bsc, hp, hroll in kfs:
        pb["Pelvis"].location = Vector((0.0, 0.0, dz))
        pb["Pelvis"].keyframe_insert("location", frame=fr)

        pb["Belly"].rotation_euler = Euler((math.radians(fwd_sign * bp), 0.0, math.radians(broll)), "XYZ")
        pb["Belly"].scale = Vector((bsc, 1.0 / math.sqrt(bsc), bsc))
        pb["Belly"].keyframe_insert("rotation_euler", frame=fr)
        pb["Belly"].keyframe_insert("scale", frame=fr)

        pb["Head"].rotation_euler = Euler((math.radians(fwd_sign * hp), math.radians(hroll * 0.4), math.radians(hroll)), "XYZ")
        pb["Head"].keyframe_insert("rotation_euler", frame=fr)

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
# 7. Preview renders (front / 3-quarter like reference / side / back)
# ---------------------------------------------------------------------------
def render_sheet(anim_frame=1):
    scene = bpy.context.scene
    scene.frame_set(anim_frame)
    bpy.context.view_layer.update()

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.use_nodes = False
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("W4V")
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

    add_area("Key",  (2.2, -3.2, 2.6), (0.0, 0.0, 0.60), 185.0, 2.4)
    add_area("Fill", (-2.4, -2.2, 1.6), (0.0, 0.0, 0.60), 85.0,  2.8)
    add_area("Back", (0.2,  3.2, 2.2), (0.0, 0.0, 0.62), 135.0, 2.4)

    cam_d = bpy.data.cameras.new("OrthoCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 2.05
    cam = bpy.data.objects.new("OrthoCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x = 660
    scene.render.resolution_y = 560

    views = [
        ("front", (-0.14, -3.5, 0.52), (-0.14, 0.0, 0.52)),
        ("ref3q", (-2.0, -2.9, 0.62), (-0.12, 0.0, 0.52)),
        ("side",  (3.5, 0.0, 52.0 * 0 + 0.52), (0.0, 0.0, 0.52)),
        ("back",  (-0.14, 3.5, 0.52), (-0.14, 0.0, 0.52)),
    ]
    paths = []
    for tag, loc, tgt in views:
        cam.location = Vector(loc)
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = f"/tmp/mf_v4_{tag}.png"
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)

    imgs = [bpy.data.images.load(p) for p in paths]
    w, h = imgs[0].size[0], imgs[0].size[1]
    sheet = bpy.data.images.new("Sheet4V", width=w * len(imgs), height=h, alpha=False)
    buf = np.ones((h, w * len(imgs), 4), dtype=np.float32)
    for idx, im in enumerate(imgs):
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        buf[:, idx * w:(idx + 1) * w, :] = arr
        bpy.data.images.remove(im)
    sheet.pixels[:] = buf.ravel()
    sheet.filepath_raw = OUT_SHEET
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    torso = build_torso_head_loft()
    leg_l = build_squat_leg("L", +1.0)
    leg_r = build_squat_leg("R", -1.0)
    foot_l = build_squat_foot("L", +1.0)
    foot_r = build_squat_foot("R", -1.0)
    arm_weld_belly = build_arm_tube_for_torso_weld("L", +1.0)
    arm_weld_raised = build_raised_arm_weld(-1.0)

    torso_parts = [torso, leg_l, leg_r, arm_weld_belly, arm_weld_raised] + foot_l + foot_r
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

    # Lock soles flat on Z = 0
    min_z = min(v.co.z for v in torso_obj.data.vertices)
    for v in torso_obj.data.vertices:
        v.co.z -= min_z
        if v.co.z < 0.006:
            v.co.z = 0.0
    torso_obj.data.update()

    # Smile crease + hands
    sculpt_smile_crease(torso_obj)
    arm_belly = build_5finger_hand("L", +1.0)
    arm_raised = build_open_hand(-1.0)

    # Paint
    paint_body_and_hands(torso_obj, arm_belly, arm_raised)

    # Decimate body & hands
    decimate_preserve(torso_obj, 7600)
    decimate_preserve(arm_belly, 1500)
    decimate_preserve(arm_raised, 1700)

    # Build face details from final decimated torso surface
    smile_line = build_smile_line(torso_obj)
    eye_objs = build_eyes(torso_obj)

    # Join torso + both hands into single body mesh
    bpy.ops.object.select_all(action="DESELECT")
    for o in (torso_obj, arm_belly, arm_raised):
        o.select_set(True)
    bpy.context.view_layer.objects.active = torso_obj
    bpy.ops.object.join()
    body_obj = bpy.context.view_layer.objects.active
    body_obj.name = "MilkFrog_Laugh_Body"
    set_smooth(body_obj)

    head_children = [smile_line] + eye_objs
    rig = build_rig(body_obj, head_children)

    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    render_sheet(1)

    # Export at 0.65 scale like previous laugh model (matches idle height in-game)
    rig.scale = (0.65, 0.65, 0.65)
    rig.location = (0.0, 0.0, 0.0)
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig, body_obj] + head_children:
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

    tris = sum(len(o.data.polygons) for o in [body_obj] + head_children)
    print(f"[BUILD_LAUGH_V4] OK | polys={tris} glb={os.path.getsize(OUT_GLB) // 1024}KB")


if __name__ == "__main__":
    main()

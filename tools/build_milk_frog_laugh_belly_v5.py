"""Build fixed Belly-Laugh Milk Frog (belly-laugh pose, reference image 2):
  - Same hunched forward belly-laugh stance as v3 (both olive hands on cream belly, 3-toed feet)
  - CLEAN face: closed happy arched eyes (thick smooth dark arcs) + big open laughing mouth built
    from smooth conforming geometry (rolled yellow lip rim, dark maroon cavity, white upper teeth
    band, rosy tongue) -- NO jagged boolean cut, NO googly teeth, NO misplaced eye arcs
  - BellyLaugh 48-frame 1.6s looping animation with a forward hunch baseline, rhythmic bounce and
    joyful head tilt; feet remain planted flat on Z=0.
"""

import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

TOOLS_DIR = "/home/jichi/PocketTerrarium/tools"
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)
sys.path.insert(0, "/home/jichi/tools/yellow_buddy_blender")

from build_milk_frog_laugh_v3 import (
    H,
    build_tube_loft,
    build_torso_head_loft,
    build_leg,
    build_3toed_foot,
    build_arm_tube_for_torso_weld,
    build_5finger_hand,
    sample_belly_y,
    decimate_preserve,
)
from build_milk_frog_laugh_v3 import T_YF, T_RX
from build_yellow_buddy import (
    hex_to_rgba,
    lerp_rgba,
    make_material,
    set_smooth,
    smoothstep,
)

OUT_GLB = "/home/jichi/PocketTerrarium/assets/models/milk_frog_laugh_belly.glb"
SCRATCH = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch"
OUT_SHEET = f"{SCRATCH}/milk_frog_laugh_belly_v5_views.png"
OUT_BLEND = f"{SCRATCH}/milk_frog_laugh_belly_v5.blend"

# Mouth opening landmarks (normalized by H; facing -Y)
MOUTH_A = 0.100 * H
MOUTH_Z_TOP = 0.908 * H
MOUTH_Z_CORNER = 0.874 * H
MOUTH_Z_BOT = 0.774 * H

# Closed happy eye arcs
EYE_CX = 0.064 * H
EYE_CZ = 0.947 * H
EYE_HALF = 0.040 * H
EYE_ARCH = 0.0200 * H
EYE_TILT = 0.0055 * H


def z_mouth_top(x):
    u = min(1.0, abs(x) / MOUTH_A)
    return MOUTH_Z_TOP + (MOUTH_Z_CORNER - MOUTH_Z_TOP) * (u ** 2.2)


def z_mouth_bot(x):
    u = min(1.0, abs(x) / MOUTH_A)
    return MOUTH_Z_BOT + (MOUTH_Z_CORNER - MOUTH_Z_BOT) * (u ** 1.9)


def _front_y(obj, x, z, fallback=-0.25 * H):
    ok, hit, nrm, _ = obj.ray_cast(Vector((x, -1.5, z)), Vector((0.0, 1.0, 0.0)))
    return hit.y if ok else fallback


# ---------------------------------------------------------------------------
# 1. Sculpt smooth mouth dent into torso (before decimation)
# ---------------------------------------------------------------------------
def sculpt_mouth_dent(torso_obj):
    mesh = torso_obj.data
    mesh.update()
    for v in mesh.vertices:
        co = v.co
        x, y, z = co.x, co.y, co.z
        if y > -0.08 * H or abs(x) > MOUTH_A * 1.25:
            continue
        u = abs(x) / MOUTH_A
        if u > 1.15:
            continue
        zt = z_mouth_top(x) + 0.010 * H
        zb = z_mouth_bot(x) - 0.010 * H
        if z > zt + 0.03 * H or z < zb - 0.03 * H:
            continue
        vv = (zt - z) / max(1e-5, (zt - zb))  # 0 at top margin .. 1 at bottom margin
        mask_u = 1.0 - smoothstep(0.82, 1.15, u)
        mask_v = smoothstep(-0.12, 0.18, vv) * (1.0 - smoothstep(0.82, 1.12, vv))
        dent = mask_u * mask_v
        if dent > 1e-4:
            co.y += dent * (0.0175 * H)
        # Slight puffed upper/lower lip ridge just outside the opening
        lip_u = 1.0 - smoothstep(0.95, 1.18, u)
        up_lip = math.exp(-(((z - (z_mouth_top(x) + 0.007 * H)) / (0.007 * H)) ** 2))
        lo_lip = math.exp(-(((z - (z_mouth_bot(x) - 0.008 * H)) / (0.008 * H)) ** 2))
        co.y -= lip_u * (0.0022 * H * up_lip + 0.0016 * H * lo_lip)
    mesh.update()


# ---------------------------------------------------------------------------
# 2. Face parts (all vertex-colored clay -> joined into the body mesh)
# ---------------------------------------------------------------------------
def _new_mesh_obj(name, bm):
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build_mouth_interior(torso_obj):
    """Smooth dark maroon cavity patch conforming to the dented face, filling the opening."""
    nu, nv = 28, 10
    bm = bmesh.new()
    grid = []
    for iu in range(nu + 1):
        u = -1.0 + 2.0 * iu / nu
        x = u * MOUTH_A * 0.97
        zt = z_mouth_top(x)
        zb = z_mouth_bot(x)
        row = []
        for iv in range(nv + 1):
            v = iv / nv
            # midpoint bias so the upper wide part has more rows
            z = zt + (zb - zt) * (v ** 0.92)
            y_surf = _front_y(torso_obj, x, z, -0.26 * H)
            # Always stay slightly IN FRONT of the dented face so the dark cavity fully covers it
            row.append(bm.verts.new((x, y_surf - 0.0040 * H, z)))
        grid.append(row)
    for iu in range(nu):
        for iv in range(nv):
            bm.faces.new((grid[iu][iv], grid[iu][iv + 1], grid[iu + 1][iv + 1], grid[iu + 1][iv]))
    bm.normal_update()
    obj = _new_mesh_obj("Mouth_Interior", bm)
    set_smooth(obj)
    return obj


def build_lip_rim(torso_obj):
    """Smooth rolled yellow lip ring framing the whole mouth opening."""
    n_top, n_bot = 26, 26
    pts = []
    # corners overlap slightly with radius fade for smooth junction
    for i in range(n_top + 1):
        u = -1.0 + 2.0 * i / n_top
        x = u * MOUTH_A
        z = z_mouth_top(x)
        y = _front_y(torso_obj, x, z) - 0.0030 * H
        end_t = 0.62 + 0.38 * math.sin(math.pi * (i / n_top))
        pts.append((x, y, z, 0.0112 * H * end_t, 0.0096 * H * end_t))
    for i in range(1, n_bot + 1):
        u = 1.0 - 2.0 * i / n_bot
        x = u * MOUTH_A
        z = z_mouth_bot(x)
        y = _front_y(torso_obj, x, z) - 0.0030 * H
        end_t = 0.62 + 0.38 * math.sin(math.pi * (i / n_bot))
        # slightly fuller lower lip
        pts.append((x, y, z, 0.0116 * H * end_t, 0.0100 * H * end_t))
    return build_tube_loft("Mouth_LipRim", pts, n_steps=72, n_seg=12)


def build_teeth_band(torso_obj, name, upper=True):
    """Clean smooth white teeth band (upper row under the upper lip / lower row above the lower lip)."""
    pts = []
    n = 25
    span = 0.88 if upper else 0.70
    for i in range(n):
        u = -span + 2.0 * span * i / (n - 1)
        x = u * MOUTH_A
        if upper:
            z_center = z_mouth_top(x) - 0.0245 * H * (1.0 - 0.06 * u * u)
            y = _front_y(torso_obj, x, z_center) - 0.0072 * H
            taper = max(0.30, 1.0 - 0.30 * (u * u))
            r_vert = 0.0185 * H * taper
            r_depth = 0.0056 * H * taper
        else:
            z_center = z_mouth_bot(x) + 0.0205 * H * (1.0 - 0.06 * u * u)
            y = _front_y(torso_obj, x, z_center) - 0.0082 * H
            taper = max(0.30, 1.0 - 0.32 * (u * u))
            r_vert = 0.0160 * H * taper
            r_depth = 0.0052 * H * taper
        pts.append((x, y, z_center, r_depth, r_vert))
    # tube along X: r1 aligns with Y depth, r2 aligns with Z vertical
    return build_tube_loft(name, pts, n_steps=40, n_seg=14)


def build_upper_teeth(torso_obj):
    return build_teeth_band(torso_obj, "Mouth_UpperTeeth", True)


def build_lower_teeth(torso_obj):
    return build_teeth_band(torso_obj, "Mouth_LowerTeeth", False)


def build_tongue(torso_obj):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1.0)
    tongue = bpy.context.active_object
    tongue.name = "Mouth_Tongue"
    zc = MOUTH_Z_BOT + 0.0390 * H
    y = _front_y(torso_obj, 0.0, zc) - 0.0056 * H
    tongue.location = Vector((0.0, y, zc))
    tongue.scale = (MOUTH_A * 0.46, 0.0056 * H, 0.0178 * H)
    set_smooth(tongue)
    return tongue


def build_eye_arcs(torso_obj):
    """Two thick smooth closed-eye arcs (happy '^' lids) hugging the brow surface."""
    eye_objs = []
    for side_name, sx in (("L", 1.0), ("R", -1.0)):
        pts = []
        n = 19
        for i in range(n):
            t = -1.0 + 2.0 * i / (n - 1)  # -1 inner .. +1 outer
            x = sx * EYE_CX + sx * EYE_HALF * t
            z = EYE_CZ + EYE_ARCH * (1.0 - t * t) + EYE_TILT * t
            y_surf = _front_y(torso_obj, x, z, -0.24 * H)
            taper = max(0.26, 0.34 + 0.66 * math.sqrt(max(0.0, 1.0 - t * t)))
            r = 0.0084 * H * taper
            pts.append((x, y_surf - 0.0010 * H, z, r * 0.62, r))
        eye = build_tube_loft(f"Eye_Arc_{side_name}", pts, n_steps=30, n_seg=12)
        eye_objs.append(eye)
    return eye_objs


# ---------------------------------------------------------------------------
# 3. Vertex colors
# ---------------------------------------------------------------------------
class Palette:
    def __init__(self):
        self.c_crown = hex_to_rgba("#FFDC42")
        self.c_body = hex_to_rgba("#F6C328")
        self.c_warm = hex_to_rgba("#E09D18")
        self.c_belly = hex_to_rgba("#EAD7B4")
        self.c_br_mid = hex_to_rgba("#645A43")
        self.c_br_dk = hex_to_rgba("#463F2E")
        self.c_throat = hex_to_rgba("#1E070B")
        self.c_throat_hi = hex_to_rgba("#48121B")
        self.c_teeth = hex_to_rgba("#F8F5EE")
        self.c_tongue = hex_to_rgba("#B84E59")
        self.c_eye = hex_to_rgba("#1B0F08")

    def body_yellow(self, zn):
        col = lerp_rgba(self.c_warm, self.c_body, smoothstep(0.14, 0.48, zn))
        return lerp_rgba(col, self.c_crown, smoothstep(0.66, 0.96, zn))


def _write_col(obj, col_fn):
    mesh = obj.data
    while len(mesh.color_attributes) > 0:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    vcol = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color_index = 0
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            c = col_fn(mesh.vertices[mesh.loops[li].vertex_index].co)
            vcol.data[li].color = (c[0], c[1], c[2], 1.0)
    mesh.update()


def paint_body_and_hands(torso_obj, arm_l, arm_r, pal):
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

    def apply_wrist_tint(col, p):
        in_t = smoothstep(0.214 * H, 0.156 * H, abs(p.x))
        dk_t = smoothstep(0.168 * H, 0.088 * H, abs(p.x))
        hand_c = lerp_rgba(pal.c_br_mid, pal.c_br_dk, dk_t)
        return lerp_rgba(col, hand_c, in_t)

    # Body
    mesh = torso_obj.data
    while len(mesh.color_attributes) > 0:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    vcol = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color_index = 0
    vcols = [None] * len(mesh.vertices)
    for vi, v in enumerate(mesh.vertices):
        p = v.co
        zn = p.z / H
        col = pal.body_yellow(zn)
        if p.y < 0.02 and abs(p.x) < 0.235 * H:
            y_surf = sample_belly_y(p.x, p.z)
            on_belly = smoothstep(0.022, 0.008, y_surf - p.y)
            bx = p.x / (0.210 * H)
            bz = (zn - 0.468) / 0.180
            if bz > 0:
                bz *= 1.05
            b_dist = math.sqrt(bx * bx + bz * bz)
            front_m = smoothstep(-0.02 * H, -0.14 * H, p.y)
            belly_m = (1.0 - smoothstep(0.84, 1.03, b_dist)) * front_m * on_belly
            col = lerp_rgba(col, pal.c_belly, belly_m)
        if p.y < -0.17 * H and 0.37 < zn < 0.48 and 0.13 * H < abs(p.x) < 0.215 * H:
            y_surf = sample_belly_y(p.x, p.z)
            if (y_surf - p.y) > 0.012:
                col = apply_wrist_tint(col, p)
        if zn < 0.095:
            ft_m = 1.0 - smoothstep(0.044, 0.088, zn)
            ft_c = lerp_rgba(pal.c_br_mid, pal.c_br_dk, 1.0 - smoothstep(0.024, 0.058, zn))
            col = lerp_rgba(col, ft_c, ft_m)
        ao = compute_ao(p, v.normal)
        vcols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vcol.data[li].color = vcols[mesh.loops[li].vertex_index]
    mesh.materials.clear()
    body_mat = bpy.data.materials.new("Mat_MilkFrog_Clay")
    body_mat.use_nodes = True
    nt = body_mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.84
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    mesh.materials.append(body_mat)
    mesh.update()

    # Both hands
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
            col = lerp_rgba(pal.c_warm, pal.c_body, smoothstep(0.32, 0.58, zn))
            col = lerp_rgba(col, pal.c_crown, smoothstep(0.66, 0.85, zn))
            col = apply_wrist_tint(col, p)
            ao = compute_ao(p, v.normal)
            acols[vi] = (col[0] * ao, col[1] * ao, col[2] * ao, 1.0)
        for poly in am.polygons:
            for li in poly.loop_indices:
                avc.data[li].color = acols[am.loops[li].vertex_index]
        am.materials.clear()
        am.materials.append(body_mat)
        am.update()
    return body_mat


def paint_face_parts(pal, body_mat, lip_rim, interior, teeth, lower_teeth, tongue, eye_objs):
    def lip_fn(p):
        c = pal.body_yellow(p.z / H)
        return (c[0], c[1], c[2])

    def interior_fn(p):
        zn = p.z / H
        # darker toward top/back (throat), slightly warmer maroon lower center
        t = smoothstep(0.79, 0.885, zn)
        col = lerp_rgba(pal.c_throat_hi, pal.c_throat, t)
        return (col[0], col[1], col[2])

    def teeth_fn(p):
        # subtle warm shade near the gum line
        t = smoothstep(0.850 * H, 0.895 * H, p.z)
        col = lerp_rgba(pal.c_teeth, hex_to_rgba("#D4C9B8"), t * 0.40)
        return (col[0], col[1], col[2])

    def lower_teeth_fn(p):
        t = 1.0 - smoothstep(0.775 * H, 0.800 * H, p.z)
        col = lerp_rgba(pal.c_teeth, hex_to_rgba("#D4C9B8"), t * 0.30)
        return (col[0], col[1], col[2])

    def tongue_fn(p):
        return (pal.c_tongue[0], pal.c_tongue[1], pal.c_tongue[2])

    def eye_fn(p):
        return (pal.c_eye[0], pal.c_eye[1], pal.c_eye[2])

    for obj, fn in (
        [(lip_rim, lip_fn), (interior, interior_fn), (teeth, teeth_fn), (lower_teeth, lower_teeth_fn), (tongue, tongue_fn)]
        + [(e, eye_fn) for e in eye_objs]
    ):
        _write_col(obj, fn)
        obj.data.materials.clear()
        obj.data.materials.append(body_mat)


# ---------------------------------------------------------------------------
# 4. Rig + hunched BellyLaugh animation
# ---------------------------------------------------------------------------
def build_rig(body_obj):
    arm_data = bpy.data.armatures.new("MilkFrogBellyLaugh_Rig_Data")
    rig = bpy.data.objects.new("MilkFrogBellyLaugh_Rig", arm_data)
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

    add_b("Root",   (0.0, 0.0, 0.0),              (0.0, 0.0, 0.14))
    add_b("Pelvis", (0.0, 0.0, 0.34 * H),         (0.0, 0.0, 0.50 * H), "Root")
    add_b("Belly",  (0.0, 0.0, 0.50 * H),         (0.0, -0.02 * H, 0.72 * H), "Pelvis", True)
    add_b("Head",   (0.0, -0.02 * H, 0.72 * H),   (0.0, -0.12 * H, 0.98 * H), "Belly", True)
    bpy.ops.object.mode_set(mode="OBJECT")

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

    # Constant forward hunch baseline (matches reference 2 laughing-over-belly posture)
    BELLY_BASE = 3.0
    HEAD_BASE = -10.0

    # (frame, pel_dz, belly_extra_pitch, belly_scale, head_extra_pitch, head_roll)
    kfs = [
        (1,  -0.018,  0.0, 1.000,  0.0, -3.0),
        (6,  -0.044,  5.5, 1.038,  5.0, -8.0),
        (12, -0.012, -1.5, 0.985, -5.0, -2.0),
        (18, -0.050,  7.0, 1.046,  6.5, -9.0),
        (24, -0.014, -1.0, 0.990, -4.5, -1.0),
        (30, -0.052,  8.5, 1.052,  8.0,  4.0),
        (36, -0.010, -2.5, 0.984, -7.0,  5.5),
        (42, -0.040,  5.0, 1.034,  4.5, -2.5),
        (49, -0.018,  0.0, 1.000,  0.0, -3.0),
    ]
    for fr, dz, bp, bsc, hp, hroll in kfs:
        pb["Pelvis"].location = Vector((0.0, 0.0, dz))
        pb["Pelvis"].keyframe_insert("location", frame=fr)

        pb["Belly"].rotation_euler = Euler((math.radians(fwd_sign * (BELLY_BASE + bp)), 0.0, 0.0), "XYZ")
        pb["Belly"].scale = Vector((bsc, 1.0 / math.sqrt(bsc), bsc))
        pb["Belly"].keyframe_insert("rotation_euler", frame=fr)
        pb["Belly"].keyframe_insert("scale", frame=fr)

        pb["Head"].rotation_euler = Euler(
            (math.radians(fwd_sign * (HEAD_BASE + hp)), math.radians(hroll * 0.4), math.radians(hroll)), "XYZ"
        )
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
# 5. Preview render
# ---------------------------------------------------------------------------
def render_sheet(anim_frame=1, out_path=OUT_SHEET):
    scene = bpy.context.scene
    scene.frame_set(anim_frame)
    bpy.context.view_layer.update()

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.use_nodes = False
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("W5V")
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

    add_area("Key",  (2.2, -3.2, 2.6), (0.0, 0.0, 0.64), 185.0, 2.4)
    add_area("Fill", (-2.4, -2.2, 1.6), (0.0, 0.0, 0.64), 85.0,  2.8)
    add_area("Back", (0.2,  3.2, 2.2), (0.0, 0.0, 0.66), 135.0, 2.4)

    cam_d = bpy.data.cameras.new("OrthoCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 1.78
    cam = bpy.data.objects.new("OrthoCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"

    # (tag, camera loc, target, ortho scale, res x, res y)
    views = [
        ("front", (0.0, -2.8, 1.65), (0.0, 0.0, 0.60), 1.75, 520, 600),
        ("ref3q", (-1.7, -2.4, 1.45), (-0.02, -0.05, 0.60), 1.75, 520, 600),
        ("side",  (3.2, -0.6, 1.20), (0.0, 0.0, 0.62), 1.75, 520, 600),
        ("face_close", (-0.30, -1.35, 1.16), (0.0, -0.10, 0.83), 0.50, 520, 520),
    ]
    paths = []
    for tag, loc, tgt, osc, rx, ry in views:
        cam_d.ortho_scale = osc
        scene.render.resolution_x = rx
        scene.render.resolution_y = ry
        cam.location = Vector(loc)
        cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = f"/tmp/mf_v5_{tag}.png"
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)

    imgs = [bpy.data.images.load(p) for p in paths]
    sizes = [tuple(im.size) for im in imgs]
    total_w = sum(w_i for w_i, _ in sizes)
    max_h = max(h_i for _, h_i in sizes)
    sheet = bpy.data.images.new("Sheet5V", width=total_w, height=max_h, alpha=False)
    buf = np.ones((max_h, total_w, 4), dtype=np.float32)
    x_off = 0
    for im, (w_i, h_i) in zip(imgs, sizes):
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h_i, w_i, 4))
        buf[:h_i, x_off:x_off + w_i, :] = arr
        x_off += w_i
        bpy.data.images.remove(im)
    sheet.pixels[:] = buf.ravel()
    sheet.filepath_raw = out_path
    sheet.file_format = "PNG"
    sheet.save()
    bpy.data.images.remove(sheet)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pal = Palette()

    torso = build_torso_head_loft()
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

    min_z = min(v.co.z for v in torso_obj.data.vertices)
    for v in torso_obj.data.vertices:
        v.co.z -= min_z
        if v.co.z < 0.006:
            v.co.z = 0.0
    torso_obj.data.update()

    # Sculpt mouth dent before decimation
    sculpt_mouth_dent(torso_obj)

    # Both 5-finger hands on belly
    arm_l = build_5finger_hand("L", +1.0)
    arm_r = build_5finger_hand("R", -1.0)

    body_mat = paint_body_and_hands(torso_obj, arm_l, arm_r, pal)

    decimate_preserve(torso_obj, 7600)
    decimate_preserve(arm_l, 1500)
    decimate_preserve(arm_r, 1500)

    # Build clean face parts on the final decimated torso surface
    interior = build_mouth_interior(torso_obj)
    lip_rim = build_lip_rim(torso_obj)
    teeth = build_upper_teeth(torso_obj)
    lower_teeth = build_lower_teeth(torso_obj)
    tongue = build_tongue(torso_obj)
    eye_objs = build_eye_arcs(torso_obj)
    paint_face_parts(pal, body_mat, lip_rim, interior, teeth, lower_teeth, tongue, eye_objs)

    # Join everything (torso, hands, face parts) into one clay mesh with Col vertex colors
    all_parts = [torso_obj, arm_l, arm_r, lip_rim, interior, teeth, lower_teeth, tongue] + eye_objs
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = torso_obj
    bpy.ops.object.join()
    body_obj = bpy.context.view_layer.objects.active
    body_obj.name = "MilkFrog_LaughBelly_Body"
    set_smooth(body_obj)

    rig = build_rig(body_obj)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    render_sheet(1, OUT_SHEET)
    render_sheet(30, f"{SCRATCH}/milk_frog_laugh_belly_v5_frame30.png")

    rig.scale = (0.65, 0.65, 0.65)
    rig.location = (0.0, 0.0, 0.0)
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in (rig, body_obj):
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

    print(f"[BUILD_BELLY_LAUGH_V5] OK | polys={len(body_obj.data.polygons)} glb={os.path.getsize(OUT_GLB) // 1024}KB")


if __name__ == "__main__":
    main()

"""
Pocket Terrarium — Automated Stop-Motion Clay Animal Rigging & Skeletal Animation Pipeline
Runs in Blender 4.2 LTS (--background):
  /home/jichi/tools/blender-4.2.23-linux-x64/blender --background --python tools/rig_all_animals.py

For all 12 core animals (cat, capybara, frog, mole, star_owl, snail, ladybug, sparrow,
squirrel, blue_butterfly, hedgehog, aurora_deer):
  1. Reuses each animal's exact handcrafted geometry builder from craft_batch2_animals.py /
     craft_batch7_animals_potion.py (preserving 100% of their Pixar clay craftsmanship & AO).
  2. Builds an anatomically tailored Blender Armature (Root -> Body -> Head/Ears/Wings/Legs/Tail/etc.)
     with clean per-part & smooth multi-bone chain vertex weights BEFORE draw-call consolidation.
  3. Runs optimize_all_glbs.consolidate_live_scene() so mobile draw calls stay 1–3 meshes & <=1450 tris,
     while Blender automatically merges & preserves all vertex groups cleanly.
  4. Authors 4 smooth looping NLA skeletal animation clips exported directly into the .glb:
       - Idle     (60f @ 30fps = 2.0s)
       - Walk     (30f @ 30fps = 1.0s)
       - Interact (48f @ 30fps = 1.6s)
       - Happy    (36f @ 30fps = 1.2s)
  5. Exports glTF/GLB with real Skeleton3D + AnimationPlayer ready for Godot 4.3!
"""

import math
import os
import sys
import bpy
from mathutils import Vector, Euler

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc
import optimize_all_glbs as opt_mod
import craft_batch2_animals as b2
import craft_batch7_animals_potion as b7

OUT_MODEL_DIR = "/home/jichi/PocketTerrarium/assets/models"
PREVIEW_DIR = "/home/jichi/.gemini/antigravity/brain/f46690e6-29c5-47d3-af44-6e5b48138f2b/scratch/rig_previews"
os.makedirs(PREVIEW_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Intercept mc.export_glb so existing build_*() functions leave live named
# sub-meshes in the scene and return their original export parameters.
# ---------------------------------------------------------------------------
_CAPTURED_EXPORT = {}


def _capture_export_glb(
    filename: str,
    ground_to_zero: bool = True,
    max_radius: float = 0.88,
    max_tris: int = 5800,
    ao_ground_z: float = 0.0,
    **kwargs,
):
    _CAPTURED_EXPORT.clear()
    _CAPTURED_EXPORT.update(
        {
            "filename": filename,
            "ground_to_zero": ground_to_zero,
            "max_radius": max_radius,
            "max_tris": max_tris,
            "ao_ground_z": ao_ground_z,
        }
    )
    return dict(_CAPTURED_EXPORT)


# ---------------------------------------------------------------------------
# Helpers: normalize geometry, assign bone weights, build Armature & NLA clips
# ---------------------------------------------------------------------------
def remove_objects_matching(prefixes):
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH" and any(obj.name.startswith(p) for p in prefixes):
            bpy.data.objects.remove(obj, do_unlink=True)


def normalize_and_bake_ao(max_radius: float, ground_to_zero: bool = True, ao_ground_z: float = 0.0):
    """Apply identical radius clamping, grounding to Z=0, and Vertex AO baking as mc.export_glb.
    Returns (xy_scale, z_shift) so bone definitions transform identically."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.update()

    min_z = 999.0
    max_r = 0.0
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wc = mw @ v.co
            min_z = min(min_z, wc.z)
            max_r = max(max_r, math.hypot(wc.x, wc.y))

    xy_scale = 1.0
    if max_radius > 0 and max_r > max_radius:
        xy_scale = max_radius / max_r
        for obj in meshes:
            obj.location.x *= xy_scale
            obj.location.y *= xy_scale
            obj.scale *= Vector((xy_scale, xy_scale, 1.0))
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            obj.select_set(False)

    z_shift = 0.0
    if ground_to_zero and abs(min_z) > 1e-4:
        z_shift = -min_z
        for obj in meshes:
            obj.location.z += z_shift

    # Apply object transforms to world space so vertex coordinates == world coordinates
    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        obj.select_set(False)

    mc.bake_vertex_ao(ground_plane_z=ao_ground_z, ao_strength=0.62, max_dist=0.72)
    return xy_scale, z_shift


def assign_part_weights(rule_fn):
    """For every live named mesh object, call rule_fn(obj_name, world_v_co) -> dict[bone_name, weight]."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in meshes:
        obj.vertex_groups.clear()
        vgs = {}

        def get_vg(bname):
            vg = vgs.get(bname)
            if vg is None:
                vg = obj.vertex_groups.new(name=bname)
                vgs[bname] = vg
            return vg

        mw = obj.matrix_world
        for v in obj.data.vertices:
            w_co = mw @ v.co
            weights = rule_fn(obj.name, w_co)
            if isinstance(weights, str):
                get_vg(weights).add([v.index], 1.0, "REPLACE")
            else:
                total = sum(max(0.0, float(w)) for w in weights.values())
                if total <= 1e-6:
                    get_vg("Root").add([v.index], 1.0, "REPLACE")
                else:
                    for bname, w in weights.items():
                        if w > 1e-4:
                            get_vg(bname).add([v.index], float(w) / total, "REPLACE")


def normalize_mesh_weights(obj, fallback_bone="Body"):
    """Ensure every vertex has valid normalized weights summing to 1.0 after decimation/join."""
    mesh = obj.data
    if not obj.vertex_groups:
        vg = obj.vertex_groups.new(name=fallback_bone)
        vg.add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        return
    fb_vg = obj.vertex_groups.get(fallback_bone) or obj.vertex_groups[0]
    for v in mesh.vertices:
        total = sum(g.weight for g in v.groups)
        if total <= 1e-5:
            fb_vg.add([v.index], 1.0, "REPLACE")
        elif abs(total - 1.0) > 1e-3:
            for g in v.groups:
                g.weight /= total


def build_armature(arm_name: str, bone_specs, xy_scale: float, z_shift: float):
    """Build a canonical vertical-aligned Blender Armature.
    Every bone has head=(x*xy, y*xy, z+z_shift), tail=head+(0, 0, length), roll=0.0.
    In PoseBone local XYZ Euler space:
      +X rotation = pitch forward (toward -Y face)
      +Y rotation = yaw around vertical up (+Z world)
      +Z rotation = roll around forward (-Y world): +Z lifts right (+X) side UP!
    """
    arm_data = bpy.data.armatures.new(arm_name)
    arm_obj = bpy.data.objects.new(arm_name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    ebones = {}
    for bname, parent_name, head_xyz, length in bone_specs:
        eb = arm_data.edit_bones.new(bname)
        hx, hy, hz = head_xyz
        head_v = Vector((hx * xy_scale, hy * xy_scale, max(0.0, hz + z_shift)))
        eb.head = head_v
        eb.tail = head_v + Vector((0.0, 0.0, max(0.06, length)))
        eb.roll = 0.0
        eb.use_connect = False
        ebones[bname] = eb

    for bname, parent_name, _, _ in bone_specs:
        if parent_name and parent_name in ebones:
            ebones[bname].parent = ebones[parent_name]

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.select_set(False)
    return arm_obj


def attach_meshes_to_armature(arm_obj, fallback_bone="Body"):
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in meshes:
        normalize_mesh_weights(obj, fallback_bone=fallback_bone)
        obj.parent = arm_obj
        mod = obj.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_obj
        mod.use_vertex_groups = True
    return meshes


def add_nla_action(arm_obj, clip_name: str, frame_end: int, keyframe_fn):
    """Author a smooth cyclic pose Action and push it to its own named NLA track."""
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    action = bpy.data.actions.new(name=clip_name)
    arm_obj.animation_data.action = action

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pb.scale = Vector((1.0, 1.0, 1.0))

    # Helper passed into keyframe_fn
    def pose(bname: str, frame: int, loc=(0.0, 0.0, 0.0), rot_deg=(0.0, 0.0, 0.0), scl=(1.0, 1.0, 1.0)):
        pb = arm_obj.pose.bones.get(bname)
        if pb is None:
            return
        # Note: in canonical vertical bone space:
        #   local X = world +X (right), local Y = world +Z (up!), local Z = world -Y (forward!)
        # Convert intuitive (dx_right, dy_fwd, dz_up) -> bone local (dx, dz, dy)
        dx, dy_fwd, dz_up = loc
        pb.location = Vector((dx, dz_up, dy_fwd))
        rx, ry, rz = rot_deg
        pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")
        pb.scale = Vector(scl)
        pb.keyframe_insert("location", frame=frame)
        pb.keyframe_insert("rotation_euler", frame=frame)
        pb.keyframe_insert("scale", frame=frame)

    keyframe_fn(pose, frame_end)

    for fc in action.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"

    bpy.ops.object.mode_set(mode="OBJECT")

    # Push to its own named NLA track so glTF exports all 4 distinct named clips
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = clip_name
    strip = track.strips.new(clip_name, 1, action)
    strip.name = clip_name
    strip.frame_end = frame_end
    arm_obj.animation_data.action = None


def export_rigged_glb(arm_obj, meshes, filename: str):
    # Reset pose to neutral rest pose before export
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm_obj.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    out_path = os.path.join(OUT_MODEL_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_bake_animation=True,
        export_anim_slide_to_zero=True,
        export_skins=True,
        export_materials="EXPORT",
        export_normals=True,
        export_attributes=True,
        export_vertex_color="ACTIVE",
        export_texcoords=False,
    )
    tris = mc.count_scene_tris()
    size_kb = os.path.getsize(out_path) // 1024
    clips = [t.name for t in arm_obj.animation_data.nla_tracks]
    print(f"[RIGGED] {filename:20s} | bones={len(arm_obj.data.bones):2d} | meshes={len(meshes)} | tris={tris:4d} | {size_kb:3d}KB | clips={clips}")
    return {"file": filename, "bones": len(arm_obj.data.bones), "tris": tris, "kb": size_kb}


def run_rig_pipeline(build_fn, remove_prefixes, bone_specs, weight_rule, anim_builder, fallback_bone="Body"):
    # Clean any stale actions / armatures from previous animal so glTF exports ONLY this animal's 4 clips!
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)
    for arm in list(bpy.data.armatures):
        bpy.data.armatures.remove(arm, do_unlink=True)
    build_fn()
    cfg = dict(_CAPTURED_EXPORT)
    if remove_prefixes:
        remove_objects_matching(remove_prefixes)
    xy_scale, z_shift = normalize_and_bake_ao(
        max_radius=cfg["max_radius"],
        ground_to_zero=cfg["ground_to_zero"],
        ao_ground_z=cfg["ao_ground_z"],
    )
    assign_part_weights(weight_rule)
    opt_mod.consolidate_live_scene(cfg["filename"])
    arm_obj = build_armature(f"{cfg['filename'].replace('.glb', '')}_Armature", bone_specs, xy_scale, z_shift)
    meshes = attach_meshes_to_armature(arm_obj, fallback_bone=fallback_bone)
    anim_builder(arm_obj)
    return export_rigged_glb(arm_obj, meshes, cfg["filename"])


# ===========================================================================
# 1. CAT — 8 bones: Root, Body, Head, Ear_L, Ear_R, Paw_L, Paw_R, Tail_1, Tail_2
# ===========================================================================
def rig_cat():
    bones = [
        ("Root",   None,     (0.0, 0.0, 0.0),    0.12),
        ("Body",   "Root",   (0.0, 0.04, 0.16),  0.18),
        ("Head",   "Body",   (0.0, -0.15, 0.36), 0.18),
        ("Ear_L",  "Head",   (-0.14, -0.17, 0.56), 0.10),
        ("Ear_R",  "Head",   (0.14, -0.17, 0.56),  0.10),
        ("Paw_L",  "Body",   (-0.11, -0.24, 0.07), 0.08),
        ("Paw_R",  "Body",   (0.11, -0.24, 0.07),  0.08),
        ("Tail_1", "Body",   (0.08, 0.32, 0.14), 0.14),
        ("Tail_2", "Tail_1", (0.35, 0.08, 0.24), 0.16),
    ]

    def weights(name, co):
        if name.startswith(("EarOut_-1", "EarIn_-1")):
            return "Ear_L"
        if name.startswith(("EarOut_1", "EarIn_1")):
            return "Ear_R"
        if name.startswith(("Head", "Muzzle", "Chin", "SmileEye", "Blush", "Nose", "Whisker")):
            return "Head"
        if name.startswith(("Paw_-", "PawToe_-")):
            return "Paw_L"
        if name.startswith(("Paw_+", "PawToe_+")):
            return "Paw_R"
        if name == "TailTip" or name == "TailRing_2":
            return {"Tail_1": 0.15, "Tail_2": 0.85}
        if name == "TailRing_1":
            return {"Tail_1": 0.50, "Tail_2": 0.50}
        if name == "TailRing_0":
            return {"Tail_1": 0.88, "Tail_2": 0.12}
        if name == "Tail":
            # Smooth continuous gradient from base (co.z ~ 0.14) -> tip (co.z ~ 0.46)
            t = max(0.0, min(1.0, (co.z - 0.14) / 0.28))
            return {"Tail_1": 1.0 - t, "Tail_2": t}
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, br, hy, hr, el, er, t1, t2 in [
                (1,  0.0,   0,  0,   0,   0,   0,   0),
                (16, 0.02,  8, -4,  10,   0,  14,  22),
                (31, 0.0,   0,  2,   0,  -8,   0,   0),
                (46, 0.02, -9,  5,  -4,  14, -14, -22),
                (61, 0.0,   0,  0,   0,   0,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, br * 0.3), scl=(1 - br * 0.6, 1 + br, 1 - br * 0.6))
                pose("Head", f, rot_deg=(3 * math.sin(f * 0.1), hy, hr))
                pose("Ear_L", f, rot_deg=(0, 0, el))
                pose("Ear_R", f, rot_deg=(0, 0, -er))
                pose("Tail_1", f, rot_deg=(0, t1, t1 * 0.4))
                pose("Tail_2", f, rot_deg=(t2 * 0.4, t2, t2 * 0.5))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            for f, dz, pitch, pl, pr, hy, t1, t2 in [
                (1,  0.00,  0,  0.03, -0.02,  0,  14,  24),
                (8,  0.035, 5, -0.02,  0.04, -5,   0,   0),
                (16, 0.00,  0, -0.02,  0.03,  0, -14, -24),
                (23, 0.035, 5,  0.04, -0.02,  5,   0,   0),
                (31, 0.00,  0,  0.03, -0.02,  0,  14,  24),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(pitch, 0, hy * 0.6))
                pose("Head", f, rot_deg=(-pitch * 0.6, hy, -hy * 0.4))
                pose("Paw_L", f, loc=(0, pl, max(0.0, pl) * 0.8), rot_deg=(-pl * 420, 0, 0))
                pose("Paw_R", f, loc=(0, pr, max(0.0, pr) * 0.8), rot_deg=(-pr * 420, 0, 0))
                pose("Tail_1", f, rot_deg=(-8, t1, t1 * 0.4))
                pose("Tail_2", f, rot_deg=(-10, t2, t2 * 0.5))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Cozy curled fire-warming / kneading / gentle purring nod
            for f, dz, hp, hr, knead_l, knead_r, t1 in [
                (1,  -0.02, 10, -5, 0.00, 0.02,  8),
                (13, -0.03, 18,  4, 0.03, 0.00, -10),
                (25, -0.02, 12,  8, 0.00, 0.03,  10),
                (37, -0.03, 16, -6, 0.03, 0.00, -8),
                (49, -0.02, 10, -5, 0.00, 0.02,  8),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(5, 0, 0), scl=(1.04, 0.94, 1.04))
                pose("Head", f, rot_deg=(hp, 0, hr))
                pose("Ear_L", f, rot_deg=(0, 0, -10))
                pose("Ear_R", f, rot_deg=(0, 0, 10))
                pose("Paw_L", f, loc=(0, knead_l * 0.5, knead_l), rot_deg=(-knead_l * 500, 0, 0))
                pose("Paw_R", f, loc=(0, knead_r * 0.5, knead_r), rot_deg=(-knead_r * 500, 0, 0))
                pose("Tail_1", f, rot_deg=(0, t1, t1 * 0.5))
                pose("Tail_2", f, rot_deg=(0, t1 * 1.4, t1 * 0.7))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, pitch, hr, paw_z, tail in [
                (1,  0.00,  0,   0, 0.00,  0),
                (10, 0.08, -10, -10, 0.06, 26),
                (19, 0.00,   6,   0, 0.00, -26),
                (28, 0.07, -10,  10, 0.06, 26),
                (37, 0.00,   0,   0, 0.00,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(pitch, 0, 0))
                pose("Head", f, rot_deg=(-pitch * 0.5, hr * 0.7, hr))
                pose("Ear_L", f, rot_deg=(0, 0, 14 if dz > 0 else 0))
                pose("Ear_R", f, rot_deg=(0, 0, -14 if dz > 0 else 0))
                pose("Paw_L", f, loc=(0, 0.02, paw_z), rot_deg=(-paw_z * 520, 0, 0))
                pose("Paw_R", f, loc=(0, 0.02, paw_z), rot_deg=(-paw_z * 520, 0, 0))
                pose("Tail_1", f, rot_deg=(-12, tail, tail * 0.5))
                pose("Tail_2", f, rot_deg=(-16, tail * 1.3, tail * 0.6))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b2.build_cat, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 2. CAPYBARA — 7 bones: Root (tub!), Body, Head, Ear_L, Ear_R, Yuzu, Steam
# ===========================================================================
def rig_capybara():
    bones = [
        ("Root",  None,   (0.0, 0.0, 0.0),      0.12),
        ("Body",  "Root", (0.0, 0.04, 0.24),    0.18),
        ("Head",  "Body", (0.0, -0.04, 0.44),   0.18),
        ("Ear_L", "Head", (-0.14, 0.03, 0.62),  0.08),
        ("Ear_R", "Head", (0.14, 0.03, 0.62),   0.08),
        ("Yuzu",  "Head", (0.0, -0.05, 0.72),   0.10),
        ("Steam", "Root", (0.0, 0.18, 0.46),    0.20),
    ]

    def weights(name, co):
        if name.startswith(("Tub", "Coping", "Onsen", "Ripple", "FloatingPetal")):
            return "Root"
        if name.startswith("SteamPuff"):
            return "Steam"
        if name.startswith("Yuzu"):
            return "Yuzu"
        if name == "CapyEar_-1":
            return "Ear_L"
        if name == "CapyEar_1":
            return "Ear_R"
        if name.startswith(("CapyHead", "CapySnout", "ZenEye", "Nostril", "CapyMouth")):
            return "Head"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, dz, hy, hr, el, er, yz, st in [
                (1,  0.00,  0,  0,  0,  0,  0,  0.00),
                (16, 0.022, 6,  4, 10,  0, -5,  0.04),
                (31, 0.00,  0,  0,  0,  0,  0,  0.07),
                (46, 0.022,-6, -4,  0, 10,  5,  0.03),
                (61, 0.00,  0,  0,  0,  0,  0,  0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz), scl=(1 - dz * 0.5, 1 + dz, 1 - dz * 0.5))
                pose("Head", f, rot_deg=(-4, hy, hr))
                pose("Ear_L", f, rot_deg=(0, 0, el))
                pose("Ear_R", f, rot_deg=(0, 0, -er))
                pose("Yuzu", f, rot_deg=(0, 0, yz))
                pose("Steam", f, loc=(0, 0, st), rot_deg=(0, st * 140, 0))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            for f, dz, hr, ew in [
                (1,  0.00, -7,  14),
                (8,  0.03,  0,   0),
                (16, 0.00,  7, -14),
                (23, 0.03,  0,   0),
                (31, 0.00, -7,  14),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(0, 0, hr * 0.4))
                pose("Head", f, rot_deg=(-3, hr * 0.8, hr))
                pose("Ear_L", f, rot_deg=(0, 0, ew))
                pose("Ear_R", f, rot_deg=(0, 0, ew))
                pose("Yuzu", f, loc=(0, 0, dz * 0.6), rot_deg=(0, 0, -hr * 1.2))
                pose("Steam", f, loc=(0, 0, dz * 1.2))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Blissful deep zen soak dip with chin up
            for f, dz, pitch, hr, st in [
                (1,  -0.01, -6,  0, 0.00),
                (13, -0.035,-16, 6, 0.05),
                (25, -0.02, -12, 0, 0.09),
                (37, -0.035,-16,-6, 0.05),
                (49, -0.01, -6,  0, 0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(pitch, 0, hr))
                pose("Ear_L", f, rot_deg=(0, 0, -12))
                pose("Ear_R", f, rot_deg=(0, 0, 12))
                pose("Yuzu", f, rot_deg=(-pitch * 0.6, 0, -hr * 0.9))
                pose("Steam", f, loc=(0, 0, st), scl=(1.04, 1.08, 1.04))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, hr, yz_z in [
                (1,  0.00,  0, 0.00),
                (10, 0.055,-12, 0.05),
                (19, 0.00,  0, 0.00),
                (28, 0.055, 12, 0.05),
                (37, 0.00,  0, 0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(-8, hr * 0.8, hr))
                pose("Ear_L", f, rot_deg=(0, 0, 22 if dz > 0 else -6))
                pose("Ear_R", f, rot_deg=(0, 0, -22 if dz > 0 else 6))
                pose("Yuzu", f, loc=(0, 0, yz_z), rot_deg=(0, yz_z * 280, -hr))
                pose("Steam", f, loc=(0, 0, dz * 1.4))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b2.build_capybara, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 3. FROG — 7 bones (pure frog without flying lilypad!):
#    Root, Body, Head, Haunch_L, Haunch_R, Arm_L, Arm_R
# ===========================================================================
def rig_frog():
    bones = [
        ("Root",     None,   (0.02, 0.0, 0.0),     0.10),
        ("Body",     "Root", (0.02, 0.02, 0.14),   0.18),
        ("Head",     "Body", (0.02, -0.05, 0.30),  0.16),
        ("Haunch_L", "Body", (-0.18, 0.06, 0.12),  0.12),
        ("Haunch_R", "Body", (0.22, 0.06, 0.12),   0.12),
        ("Arm_L",    "Body", (-0.10, -0.17, 0.10), 0.09),
        ("Arm_R",    "Body", (0.14, -0.17, 0.10),  0.09),
    ]

    def weights(name, co):
        if name.startswith(("FrogHead", "EyeDome", "EyePupil", "Emissive_EyeShine", "Blush", "FrogSmile")):
            return "Head"
        if name.startswith(("Haunch_-1", "BackFoot_-1")):
            return "Haunch_L"
        if name.startswith(("Haunch_1", "BackFoot_1")):
            return "Haunch_R"
        if name.startswith(("FrontArm_-1", "FrontHand_-1")):
            return "Arm_L"
        if name.startswith(("FrontArm_1", "FrontHand_1")):
            return "Arm_R"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, puff, hr, hy in [
                (1,  0.00,  0,  0),
                (16, 0.06,  4,  7),
                (31, 0.00,  0,  0),
                (46, 0.05, -4, -7),
                (61, 0.00,  0,  0),
            ]:
                pose("Body", f, scl=(1 + puff * 1.1, 1 - puff * 0.4, 1 + puff * 1.1))
                pose("Head", f, rot_deg=(-puff * 80, hy, hr))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # True joyful frog leap: crouch -> kick hind legs back while arms reach gently forward -> land!
            for f, dz, bp, haunch_rx, arm_rx, scl_y in [
                (1,  0.00,   4,   0,   0, 0.90),
                (6, -0.02,  10, -14,   8, 0.84),
                (14, 0.12, -16, -42, -26, 1.12),
                (22, 0.08,   6, -18,  14, 1.04),
                (27,-0.015,  6,  -6,   6, 0.88),
                (31, 0.00,   4,   0,   0, 0.90),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0), scl=(1.0 / math.sqrt(scl_y), scl_y, 1.0 / math.sqrt(scl_y)))
                pose("Head", f, rot_deg=(-bp * 0.45, 0, 0))
                pose("Haunch_L", f, rot_deg=(haunch_rx, 0, 14 if dz > 0.05 else 0))
                pose("Haunch_R", f, rot_deg=(haunch_rx, 0, -14 if dz > 0.05 else 0))
                pose("Arm_L", f, rot_deg=(arm_rx, 0, 10 if dz > 0.05 else 0))
                pose("Arm_R", f, rot_deg=(arm_rx, 0, -10 if dz > 0.05 else 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Big proud ribbit puff + splashing front hands!
            for f, puff, hp, al, ar in [
                (1,  0.00,   0,   0,   0),
                (10, 0.12, -14, -36,  10),
                (20, 0.03,   4,  10, -36),
                (32, 0.14, -18, -40, -40),
                (49, 0.00,   0,   0,   0),
            ]:
                pose("Body", f, scl=(1 + puff * 1.25, 1 + puff * 0.4, 1 + puff * 1.25))
                pose("Head", f, rot_deg=(hp, 0, 0))
                pose("Arm_L", f, rot_deg=(al, 0, al * 0.4))
                pose("Arm_R", f, rot_deg=(ar, 0, -ar * 0.4))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, arm_up, haunch in [
                (1,  0.00,   0,  0),
                (10, 0.14, -55, 42),
                (19, 0.00,   0, -8),
                (28, 0.14, -55, 42),
                (37, 0.00,   0,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(-dz * 120, 0, 0))
                pose("Head", f, rot_deg=(-dz * 80, 0, 12 if f == 10 else (-12 if f == 28 else 0)))
                pose("Arm_L", f, rot_deg=(arm_up, 0, -arm_up * 0.5))
                pose("Arm_R", f, rot_deg=(arm_up, 0, arm_up * 0.5))
                pose("Haunch_L", f, rot_deg=(haunch, 0, 0))
                pose("Haunch_R", f, rot_deg=(haunch, 0, 0))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b2.build_frog, ("LilyPad", "Lotus"), bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 4. MOLE — 6 bones: Root (EarthMound!), Body, Head (+Helmet), Arm_L, Arm_R
# ===========================================================================
def rig_mole():
    bones = [
        ("Root",  None,   (0.0, 0.0, 0.0),      0.10),
        ("Body",  "Root", (0.0, 0.02, 0.16),    0.20),
        ("Head",  "Body", (0.0, -0.02, 0.38),   0.22),
        ("Arm_L", "Body", (-0.19, -0.14, 0.18), 0.10),
        ("Arm_R", "Body", (0.19, -0.14, 0.18),  0.10),
    ]

    def weights(name, co):
        if name == "EarthMound":
            return "Root"
        if name.startswith(("MoleArm_-1", "MolePaw_-1")):
            return "Arm_L"
        if name.startswith(("MoleArm_1", "MolePaw_1")):
            return "Arm_R"
        if name.startswith(("MoleHead", "MoleSnout", "MoleNose", "MoleEye", "Emissive_MoleShine", "MoleSmile", "MinerHelmet", "Helmet", "Lamp", "Emissive_Headlamp")):
            return "Head"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, dz, hy, hp in [
                (1,  0.00,   0,  0),
                (16, 0.025, 18, -4),
                (31, 0.00,   0,  3),
                (46, 0.025,-18, -4),
                (61, 0.00,   0,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(hp, hy, hy * 0.2))
                pose("Arm_L", f, rot_deg=(dz * 300, 0, 0))
                pose("Arm_R", f, rot_deg=(-dz * 300, 0, 0))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Energetic digging paw paddle!
            for f, dz, al, ar, hy in [
                (1,  0.00, -34,  24, -8),
                (8,  0.03,   0,   0,  0),
                (16, 0.00,  24, -34,  8),
                (23, 0.03,   0,   0,  0),
                (31, 0.00, -34,  24, -8),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(6, hy * 0.5, 0))
                pose("Head", f, rot_deg=(-4, hy, 0))
                pose("Arm_L", f, loc=(0, 0, max(0, -al) * 0.001), rot_deg=(al, 0, -10))
                pose("Arm_R", f, loc=(0, 0, max(0, -ar) * 0.001), rot_deg=(ar, 0, 10))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Duck into mound -> pop up high -> shine headlamp left & right admiring crystals!
            for f, dz, hy, hp, arm_w in [
                (1,   0.00,   0,   0,   0),
                (10, -0.09,   0,  10,  15),
                (20,  0.06, -28, -12, -35),
                (34,  0.06,  28, -12, -35),
                (49,  0.00,   0,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(hp, hy, hy * 0.25))
                pose("Arm_L", f, rot_deg=(arm_w, 0, -arm_w * 0.3))
                pose("Arm_R", f, rot_deg=(arm_w, 0, arm_w * 0.3))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, arm_up, hr in [
                (1,  0.00,   0,   0),
                (10, 0.10, -52, -12),
                (19, 0.00, -10,   0),
                (28, 0.10, -52,  12),
                (37, 0.00,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(-8, hr, hr))
                pose("Arm_L", f, rot_deg=(arm_up, 0, 20))
                pose("Arm_R", f, rot_deg=(arm_up, 0, -20))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b2.build_mole, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 5. STAR_OWL — 8 bones: Root, Body, Head, EarTuft_L, EarTuft_R, Wing_L, Wing_R, Tail
# ===========================================================================
def rig_star_owl():
    bones = [
        ("Root",      None,   (0.0, 0.0, 0.0),      0.10),
        ("Body",      "Root", (0.0, 0.0, 0.20),     0.22),
        ("Head",      "Body", (0.0, -0.02, 0.46),   0.20),
        ("EarTuft_L", "Head", (-0.16, -0.01, 0.68), 0.10),
        ("EarTuft_R", "Head", (0.16, -0.01, 0.68),  0.10),
        ("Wing_L",    "Body", (-0.20, 0.02, 0.36),  0.16),
        ("Wing_R",    "Body", (0.20, 0.02, 0.36),   0.16),
        ("Tail",      "Body", (0.0, 0.22, 0.16),    0.10),
    ]

    def weights(name, co):
        if name == "EarTuft_-1":
            return "EarTuft_L"
        if name == "EarTuft_1":
            return "EarTuft_R"
        if name.startswith(("OwlHead", "FaceDisc", "Emissive_Iris", "Pupil", "Emissive_Shine", "OwlBeak")):
            return "Head"
        if name.startswith(("WingMain_-1", "WingTip_-1")):
            return "Wing_L"
        if name.startswith(("WingMain_1", "WingTip_1")):
            return "Wing_R"
        if name == "TailFan":
            return "Tail"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, dz, hy, hr, w in [
                (1,  0.00,   0,  0,  0),
                (16, 0.015, 22,  8,  6),
                (31, 0.00,   0,  0,  0),
                (46, 0.015,-22, -8,  6),
                (61, 0.00,   0,  0,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(0, hy, hr))
                pose("EarTuft_L", f, rot_deg=(0, 0, w))
                pose("EarTuft_R", f, rot_deg=(0, 0, -w))
                pose("Wing_L", f, rot_deg=(0, 0, -w))
                pose("Wing_R", f, rot_deg=(0, 0, w))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Full graceful owl wing-flapping flight!
            for f, dz, flap, bp, tail_rx in [
                (1,  0.00, -12,  10, -8),
                (8,  0.06, -58,  14, 14),
                (16, 0.02,  18,   8, -12),
                (23, 0.06, -58,  14, 14),
                (31, 0.00, -12,  10, -8),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0))
                pose("Head", f, rot_deg=(-bp * 0.7, 0, 0))
                # Wing_L at -X: -rz lifts wing UP; Wing_R at +X: +rz lifts wing UP
                pose("Wing_L", f, rot_deg=(12, 0, flap))
                pose("Wing_R", f, rot_deg=(12, 0, -flap))
                pose("Tail", f, rot_deg=(tail_rx, 0, 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Iconic owl curious head-tilt!
            for f, hr, hy, w, tuft in [
                (1,    0,   0,   0,  0),
                (12,  42,  14, -18, 12),
                (24,  38,  10,  -8,  8),
                (36, -42, -14, -18, 12),
                (49,   0,   0,   0,  0),
            ]:
                pose("Head", f, rot_deg=(4, hy, hr))
                pose("EarTuft_L", f, rot_deg=(0, 0, tuft))
                pose("EarTuft_R", f, rot_deg=(0, 0, -tuft))
                pose("Wing_L", f, rot_deg=(0, 0, w))
                pose("Wing_R", f, rot_deg=(0, 0, -w))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, flap, hr in [
                (1,  0.00,   0,   0),
                (10, 0.10, -64, -16),
                (19, 0.02,  10,   0),
                (28, 0.10, -64,  16),
                (37, 0.00,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(-6, hr * 0.8, hr))
                pose("Wing_L", f, rot_deg=(10, 0, flap))
                pose("Wing_R", f, rot_deg=(10, 0, -flap))
                pose("Tail", f, rot_deg=(-flap * 0.3, 0, 0))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b2.build_star_owl, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 6. SNAIL — 6 bones (pure snail without floating leaf!):
#    Root, Body, Shell, Head, Stalk_L, Stalk_R
# ===========================================================================
def rig_snail():
    bones = [
        ("Root",    None,   (0.0, 0.0, 0.0),      0.08),
        ("Body",    "Root", (0.0, 0.0, 0.09),     0.14),
        ("Shell",   "Body", (0.0, 0.08, 0.20),    0.22),
        ("Head",    "Body", (0.0, -0.22, 0.16),   0.14),
        ("Stalk_L", "Head", (-0.055, -0.29, 0.25), 0.12),
        ("Stalk_R", "Head", (0.055, -0.29, 0.25),  0.12),
    ]

    def weights(name, co):
        if name.startswith(("SpiralShell", "Shell")):
            return "Shell"
        if name in ("Stalk_-1", "Eye_-1"):
            return "Stalk_L"
        if name in ("Stalk_1", "Eye_1"):
            return "Stalk_R"
        if name.startswith(("Head", "Blush", "Mouth")):
            return "Head"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, sl, sr, sh in [
                (1,  0,   0,  0),
                (16, 16, -8,  4),
                (31, 0,  14,  0),
                (46,-14, -6, -4),
                (61, 0,   0,  0),
            ]:
                pose("Head", f, rot_deg=(4 * math.sin(f * 0.1), sh * 2.2, 0))
                pose("Stalk_L", f, rot_deg=(sl, 0, sl * 0.6))
                pose("Stalk_R", f, rot_deg=(sr, 0, -sr * 0.6))
                pose("Shell", f, rot_deg=(0, 0, sh))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Inchworm stretch-and-catch-up crawl + independent eyestalk sweeping!
            for f, stretch, hd_fwd, sh_rx, sl, sr in [
                (1,  1.00, 0.00,  0,  0,  0),
                (10, 1.14, 0.04, -8, 18,-10),
                (18, 0.92, 0.01,  8, -8, 16),
                (26, 1.06, 0.03, -4, 12, -8),
                (31, 1.00, 0.00,  0,  0,  0),
            ]:
                pose("Body", f, scl=(1.0 / math.sqrt(stretch), 1.0, stretch))
                pose("Head", f, loc=(0, hd_fwd, 0.01), rot_deg=(-4, 0, 0))
                pose("Shell", f, rot_deg=(sh_rx, 0, sh_rx * 0.6))
                pose("Stalk_L", f, rot_deg=(sl, 0, sl * 0.4))
                pose("Stalk_R", f, rot_deg=(sr, 0, -sr * 0.4))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            for f, fwd, pitch, sl, sr in [
                (1,  0.00,  0,   0,   0),
                (12, 0.04, 14,  24,  10),
                (24, 0.05, 18,  -8,  24),
                (36, 0.03, 10,  20,  20),
                (49, 0.00,  0,   0,   0),
            ]:
                pose("Head", f, loc=(0, fwd, 0.02), rot_deg=(pitch, 0, 0))
                pose("Stalk_L", f, rot_deg=(sl, 0, 12))
                pose("Stalk_R", f, rot_deg=(sr, 0, -12))
                pose("Shell", f, rot_deg=(-pitch * 0.4, 0, 0))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            # Shy tuck then joyful pop-out waving both eyestalks!
            for f, hd_z, sh_rx, st in [
                (1,   0.00,   0,   0),
                (10, -0.05,  14, -22),
                (20,  0.04, -12,  26),
                (29,  0.02,  -6, -18),
                (37,  0.00,   0,   0),
            ]:
                pose("Head", f, loc=(0, -hd_z * 0.6, hd_z), rot_deg=(-hd_z * 260, 0, 0))
                pose("Shell", f, rot_deg=(sh_rx, 0, sh_rx * 0.6))
                pose("Stalk_L", f, rot_deg=(st, 0, st * 0.8))
                pose("Stalk_R", f, rot_deg=(st, 0, -st * 0.8))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_snail, ("LeafBase",), bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 7. LADYBUG — 8 bones (pure ladybug without floating leaf pad!):
#    Root, Body, Shell, Head, Ant_L, Ant_R, Legs_A, Legs_B
# ===========================================================================
def rig_ladybug():
    bones = [
        ("Root",   None,   (0.0, 0.0, 0.0),       0.08),
        ("Body",   "Root", (0.0, 0.04, 0.14),     0.16),
        ("Shell",  "Body", (0.0, 0.04, 0.22),     0.18),
        ("Head",   "Body", (0.0, -0.22, 0.20),    0.14),
        ("Ant_L",  "Head", (-0.06, -0.30, 0.30),  0.10),
        ("Ant_R",  "Head", (0.06, -0.30, 0.30),   0.10),
        ("Legs_A", "Body", (0.0, 0.04, 0.12),     0.08),
        ("Legs_B", "Body", (0.0, 0.04, 0.12),     0.08),
    ]

    def weights(name, co):
        if name.startswith(("RedShell", "WingSeam", "Spot_")):
            return "Shell"
        if name in ("Antenna_-1", "AntTip_-1"):
            return "Ant_L"
        if name in ("Antenna_1", "AntTip_1"):
            return "Ant_R"
        if name.startswith(("Head", "EyeRing", "Pupil", "Blush")):
            return "Head"
        if name.startswith("Leg_"):
            # Alternating tripod gait: (-1,-0.10), (1,+0.06), (-1,+0.22) -> Legs_A; others -> Legs_B
            if name in ("Leg_-1_-0.10", "Leg_1_+0.06", "Leg_-1_+0.22"):
                return "Legs_A"
            return "Legs_B"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, al, ar, hy in [
                (1,  0,   0,  0),
                (16, 16, -6,  8),
                (31, 0,  16,  0),
                (46,-10, -8, -8),
                (61, 0,   0,  0),
            ]:
                pose("Head", f, rot_deg=(0, hy, hy * 0.3))
                pose("Ant_L", f, rot_deg=(al, 0, al * 0.5))
                pose("Ant_R", f, rot_deg=(ar, 0, -ar * 0.5))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Brisk alternating hexapod tripod scuttle keeping all 6 legs cleanly below the red shell!
            for f, sw, dz in [
                (1,  12, 0.00),
                (8,   0, 0.015),
                (16,-12, 0.00),
                (23,  0, 0.015),
                (31, 12, 0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(0, sw * 0.20, sw * 0.22))
                pose("Legs_A", f, loc=(0, sw * 0.0012, 0), rot_deg=(0, sw * 0.9, 0))
                pose("Legs_B", f, loc=(0, -sw * 0.0012, 0), rot_deg=(0, -sw * 0.9, 0))
                pose("Head", f, rot_deg=(3, -sw * 0.3, 0))
                pose("Ant_L", f, rot_deg=(sw * 0.9, 0, 8))
                pose("Ant_R", f, rot_deg=(-sw * 0.9, 0, -8))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            for f, hp, ant, sh in [
                (1,   0,   0,  0),
                (12, 18,  24, -6),
                (24, 12, -14,  0),
                (36, 20,  24, -8),
                (49,  0,   0,  0),
            ]:
                pose("Head", f, rot_deg=(hp, 0, 0))
                pose("Ant_L", f, rot_deg=(ant, 0, 12))
                pose("Ant_R", f, rot_deg=(-ant, 0, -12))
                pose("Shell", f, loc=(0, 0, max(0, -sh) * 0.002), rot_deg=(sh, 0, 0))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            # Wing-shell buzz lift + joyful bounce!
            for f, dz, sh_z, sh_rx in [
                (1,  0.00, 0.00,   0),
                (6,  0.06, 0.03, -16),
                (12, 0.08, 0.01,  -6),
                (18, 0.06, 0.035,-18),
                (24, 0.08, 0.01,  -6),
                (30, 0.04, 0.025,-14),
                (37, 0.00, 0.00,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Shell", f, loc=(0, 0, sh_z), rot_deg=(sh_rx, 0, 0), scl=(1.06, 1.02, 1.04))
                pose("Legs_A", f, rot_deg=(18 if dz > 0.04 else 0, 14, 0))
                pose("Legs_B", f, rot_deg=(-18 if dz > 0.04 else 0, -14, 0))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_ladybug, ("LeafPad", "LeafVein"), bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 8. SPARROW — 6 bones (pure mochi sparrow without floating twig!):
#    Root, Body, Wing_L, Wing_R, Tail, Feet
# ===========================================================================
def rig_sparrow():
    bones = [
        ("Root",   None,   (0.0, 0.0, 0.0),      0.08),
        ("Body",   "Root", (0.0, 0.02, 0.28),    0.22),
        ("Wing_L", "Body", (-0.175, 0.03, 0.39), 0.14),
        ("Wing_R", "Body", (0.175, 0.03, 0.39),  0.14),
        ("Tail",   "Body", (0.0, 0.23, 0.35),    0.12),
        ("Feet",   "Root", (0.0, -0.02, 0.10),   0.08),
    ]

    def weights(name, co):
        if name in ("Wing_-1", "WingTip_-1"):
            return "Wing_L"
        if name in ("Wing_1", "WingTip_1"):
            return "Wing_R"
        if name.startswith("Tail_"):
            return "Tail"
        if name.startswith(("Leg_", "Foot_", "FootToe_")):
            return "Feet"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, hy, hr, tr, wf in [
                (1,    0,  0,   0,  0),
                (12,  20,  8, -14, -6),
                (28,  20,  8,   0,  0),
                (40, -18, -7, -14, -6),
                (61,   0,  0,   0,  0),
            ]:
                pose("Body", f, rot_deg=(0, hy, hr))
                pose("Tail", f, rot_deg=(tr, 0, 0))
                pose("Wing_L", f, rot_deg=(0, 0, wf))
                pose("Wing_R", f, rot_deg=(0, 0, -wf))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Brisk double bird hop with clean shoulder-anchored wing flutters!
            for f, dz, bp, flap, tail_rx in [
                (1,  0.00,  4,   0,   0),
                (8,  0.08, -7, -28, -18),
                (16, 0.00,  5,   0,   8),
                (23, 0.08, -7, -28, -18),
                (31, 0.00,  4,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0))
                pose("Feet", f, loc=(0, 0, dz * 0.8), rot_deg=(dz * 180, 0, 0))
                pose("Wing_L", f, rot_deg=(6, 0, flap))
                pose("Wing_R", f, rot_deg=(6, 0, -flap))
                pose("Tail", f, rot_deg=(tail_rx, 0, 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Classic rapid 3-tap sparrow pecking + cute side head-tilt!
            for f, bp, tail_rx, hr in [
                (1,   0,   0,  0),
                (6,  34, -24,  0),
                (11,  4,   0,  0),
                (16, 36, -26,  0),
                (21,  4,   0,  0),
                (26, 34, -24,  0),
                (33, -6,  10, 16),
                (42, -6,  10, -14),
                (49,  0,   0,  0),
            ]:
                pose("Body", f, rot_deg=(bp, 0, hr))
                pose("Tail", f, rot_deg=(tail_rx, 0, 0))
                pose("Wing_L", f, rot_deg=(0, 0, -10 if bp > 20 else 0))
                pose("Wing_R", f, rot_deg=(0, 0, 10 if bp > 20 else 0))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, flap, hr in [
                (1,  0.00,   0,  0),
                (7,  0.10, -38, -12),
                (13, 0.04,   6,  0),
                (19, 0.11, -38, 12),
                (25, 0.04,   6,  0),
                (31, 0.08, -32, -8),
                (37, 0.00,   0,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(-6, 0, hr))
                pose("Feet", f, loc=(0, 0, dz * 0.8))
                pose("Wing_L", f, rot_deg=(8, 0, flap))
                pose("Wing_R", f, rot_deg=(8, 0, -flap))
                pose("Tail", f, rot_deg=(-flap * 0.4, 0, 0))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_sparrow, ("PerchMoss", "PerchTwig"), bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 9. SQUIRREL — 9 bones:
#    Root, Body, Head, Ear_L, Ear_R, Paws_Cone, Tail_1, Tail_2
# ===========================================================================
def rig_squirrel():
    bones = [
        ("Root",      None,     (0.0, 0.0, 0.0),      0.08),
        ("Body",      "Root",   (0.0, 0.02, 0.14),    0.24),
        ("Head",      "Body",   (0.0, -0.02, 0.42),   0.18),
        ("Ear_L",     "Head",   (-0.14, 0.0, 0.62),   0.10),
        ("Ear_R",     "Head",   (0.14, 0.0, 0.62),    0.10),
        ("Paws_Cone", "Body",   (0.0, -0.18, 0.24),   0.14),
        ("Tail_1",    "Body",   (0.0, 0.22, 0.18),    0.24),
        ("Tail_2",    "Tail_1", (0.0, 0.36, 0.46),    0.28),
    ]

    def weights(name, co):
        if name in ("Ear_-1", "EarIn_-1"):
            return "Ear_L"
        if name in ("Ear_1", "EarIn_1"):
            return "Ear_R"
        if name.startswith(("Head", "Muzzle", "Nose", "Eye_", "Blush_")):
            return "Head"
        if name.startswith(("ConeCore", "ConeScale", "Paw_")):
            return "Paws_Cone"
        if name == "TailAccent":
            return "Tail_2"
        if name.startswith("FluffyTail"):
            t = max(0.0, min(1.0, (co.z - 0.24) / 0.34))
            return {"Tail_1": 1.0 - t, "Tail_2": t}
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, hy, t1, t2, cone_z in [
                (1,    0,  0,   0, 0.00),
                (16,  14,  8,  14, 0.015),
                (31,   0,  0,   0, 0.00),
                (46, -14, -8, -14, 0.015),
                (61,   0,  0,   0, 0.00),
            ]:
                pose("Head", f, rot_deg=(0, hy, hy * 0.25))
                pose("Ear_L", f, rot_deg=(0, 0, abs(hy) * 0.6))
                pose("Ear_R", f, rot_deg=(0, 0, -abs(hy) * 0.6))
                pose("Paws_Cone", f, loc=(0, 0, cone_z))
                pose("Tail_1", f, rot_deg=(t1 * 0.6, t1, t1 * 0.5))
                pose("Tail_2", f, rot_deg=(t2 * 0.8, t2, t2 * 0.6))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Energetic squirrel bounding hops + big bushy tail wave!
            for f, dz, bp, t1, t2 in [
                (1,  0.00,  10, -14, -22),
                (8,  0.11, -12,  18,  28),
                (16, 0.00,  10, -14, -22),
                (23, 0.11, -12,  18,  28),
                (31, 0.00,  10, -14, -22),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0))
                pose("Head", f, rot_deg=(-bp * 0.5, 0, 0))
                pose("Paws_Cone", f, loc=(0, 0, dz * 0.2), rot_deg=(-bp * 0.6, 0, 0))
                pose("Tail_1", f, rot_deg=(t1, 0, 0))
                pose("Tail_2", f, rot_deg=(t2, 0, 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Adorable rapid pinecone nibbling!
            for f, hp, cone_z, t1 in [
                (1,   0, 0.03,   0),
                (6,  14, 0.06,  12),
                (11,  2, 0.04,  -8),
                (16, 16, 0.065, 14),
                (21,  2, 0.04, -10),
                (26, 15, 0.06,  12),
                (31,  2, 0.04,  -8),
                (37, 14, 0.055, 10),
                (49,  0, 0.03,   0),
            ]:
                pose("Head", f, rot_deg=(hp, 0, 0))
                pose("Paws_Cone", f, loc=(0, -0.01, cone_z), rot_deg=(-16, 0, 0))
                pose("Ear_L", f, rot_deg=(0, 0, hp * 0.7))
                pose("Ear_R", f, rot_deg=(0, 0, -hp * 0.7))
                pose("Tail_1", f, rot_deg=(t1 * 0.6, t1, 0))
                pose("Tail_2", f, rot_deg=(t1, t1 * 1.2, 0))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, cone_z, tail in [
                (1,  0.00, 0.00,   0),
                (10, 0.12, 0.08,  26),
                (19, 0.00, 0.02, -26),
                (28, 0.12, 0.08,  26),
                (37, 0.00, 0.00,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Head", f, rot_deg=(-10 if dz > 0 else 4, 0, tail * 0.4))
                pose("Paws_Cone", f, loc=(0, 0, cone_z), rot_deg=(-22 if dz > 0 else 0, 0, 0))
                pose("Tail_1", f, rot_deg=(-10, tail, tail * 0.5))
                pose("Tail_2", f, rot_deg=(-16, tail * 1.4, tail * 0.6))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_squirrel, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 10. BLUE_BUTTERFLY — 6 bones (pure butterfly without floating moss blob!):
#     Root, Body, Wing_L, Wing_R, Ant_L, Ant_R
# ===========================================================================
def rig_blue_butterfly():
    bones = [
        ("Root",   None,   (0.0, 0.0, 0.0),       0.08),
        ("Body",   "Root", (0.0, 0.0, 0.38),      0.14),
        ("Wing_L", "Body", (-0.048, 0.0, 0.38),   0.18),
        ("Wing_R", "Body", (0.048, 0.0, 0.38),    0.18),
        ("Ant_L",  "Body", (-0.024, -0.17, 0.44), 0.10),
        ("Ant_R",  "Body", (0.024, -0.17, 0.44),  0.10),
    ]

    def weights(name, co):
        if name in ("ForeRim_-1", "Emissive_Fore_-1", "Emissive_ForeSpot_-1", "HindRim_-1", "Emissive_Hind_-1"):
            return "Wing_L"
        if name in ("ForeRim_1", "Emissive_Fore_1", "Emissive_ForeSpot_1", "HindRim_1", "Emissive_Hind_1"):
            return "Wing_R"
        if name in ("Antenna_-1", "AntTip_-1"):
            return "Ant_L"
        if name in ("Antenna_1", "AntTip_1"):
            return "Ant_R"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            # Graceful symmetric butterfly wing breathing (V-open 12deg <-> 42deg)!
            for f, w_up, dz in [
                (1,   10,  0.00),
                (16,  42,  0.03),
                (31,  10,  0.00),
                (46,  42,  0.03),
                (61,  10,  0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(6, 0, 0))
                # Wing_L at -X: -rz lifts UP, +rz beats DOWN. Wing_R at +X: +rz lifts UP, -rz beats DOWN.
                pose("Wing_L", f, rot_deg=(0, 0, -w_up))
                pose("Wing_R", f, rot_deg=(0, 0, w_up))
                pose("Ant_L", f, rot_deg=(w_up * 0.25, 0, 0))
                pose("Ant_R", f, rot_deg=(w_up * 0.25, 0, 0))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Silky full-amplitude symmetric butterfly flight flap!
            for f, w_up, dz, bp in [
                (1,   54,  0.00,  10),
                (8,  -22,  0.055,  2),
                (16,  54,  0.00,  10),
                (23, -22,  0.055,  2),
                (31,  54,  0.00,  10),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0))
                pose("Wing_L", f, rot_deg=(0, 0, -w_up))
                pose("Wing_R", f, rot_deg=(0, 0, w_up))
                pose("Ant_L", f, rot_deg=(w_up * 0.18, 0, 0))
                pose("Ant_R", f, rot_deg=(w_up * 0.18, 0, 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Rapid delicate hovering nectar-sipping flutter!
            for f in range(1, 50, 4):
                w_up = 44 if ((f // 4) % 2 == 0) else 4
                dip = -0.04 * math.sin((f - 1) / 48.0 * math.pi)
                pose("Body", f, loc=(0, 0, dip), rot_deg=(14 if dip < -0.02 else 6, 0, 0))
                pose("Wing_L", f, rot_deg=(0, 0, -w_up))
                pose("Wing_R", f, rot_deg=(0, 0, w_up))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, w_up, dz in [
                (1,   58, 0.00),
                (7,  -26, 0.08),
                (13,  58, 0.02),
                (19, -26, 0.10),
                (25,  58, 0.02),
                (31, -26, 0.08),
                (37,  58, 0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(-4, 0, 0))
                pose("Wing_L", f, rot_deg=(0, 0, -w_up))
                pose("Wing_R", f, rot_deg=(0, 0, w_up))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_blue_butterfly, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 11. HEDGEHOG — 8 bones:
#     Root, Body, Head, Paw_FL, Paw_FR, Paw_BL, Paw_BR, Berries
# ===========================================================================
def rig_hedgehog():
    bones = [
        ("Root",    None,   (0.0, 0.0, 0.0),      0.08),
        ("Body",    "Root", (0.0, 0.06, 0.16),    0.18),
        ("Head",    "Body", (0.0, -0.22, 0.20),   0.16),
        ("Paw_FL",  "Body", (-0.14, -0.24, 0.05), 0.07),
        ("Paw_FR",  "Body", (0.14, -0.24, 0.05),  0.07),
        ("Paw_BL",  "Body", (-0.16, 0.15, 0.05),  0.07),
        ("Paw_BR",  "Body", (0.16, 0.15, 0.05),   0.07),
        ("Berries", "Body", (0.0, 0.14, 0.50),    0.10),
    ]

    def weights(name, co):
        if name.startswith(("Head", "Snout", "Nose", "Ear_", "Eye_", "Emissive_EyeShine_", "Blush_")):
            return "Head"
        if name == "PawF_-1":
            return "Paw_FL"
        if name == "PawF_1":
            return "Paw_FR"
        if name == "PawB_-1":
            return "Paw_BL"
        if name == "PawB_1":
            return "Paw_BR"
        if name.startswith(("BackBerry", "BackLeaf")):
            return "Berries"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, hp, hy, br in [
                (1,   0,  0, 0.00),
                (16,  8, 10, 0.02),
                (31, -2,  0, 0.00),
                (46,  8,-10, 0.02),
                (61,  0,  0, 0.00),
            ]:
                pose("Body", f, scl=(1 + br * 0.8, 1 - br * 0.4, 1 + br * 0.8))
                pose("Head", f, rot_deg=(hp, hy, 0))
                pose("Berries", f, rot_deg=(0, 0, hy * 0.5))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Adorable chubby 4-paw waddling scurry + bouncy back berries!
            for f, waddle, step, dz in [
                (1,   8,  0.035, 0.00),
                (8,   0,  0.000, 0.025),
                (16, -8, -0.035, 0.00),
                (23,  0,  0.000, 0.025),
                (31,  8,  0.035, 0.00),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(0, waddle * 0.4, waddle))
                pose("Head", f, rot_deg=(4, -waddle * 0.5, -waddle * 0.5))
                pose("Paw_FL", f, loc=(0, step, max(0, step) * 0.7))
                pose("Paw_BR", f, loc=(0, step, max(0, step) * 0.7))
                pose("Paw_FR", f, loc=(0, -step, max(0, -step) * 0.7))
                pose("Paw_BL", f, loc=(0, -step, max(0, -step) * 0.7))
                pose("Berries", f, loc=(0, 0, dz * 0.6), rot_deg=(0, 0, -waddle * 1.4))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Curious rapid nose-sniffing bob!
            for f, hp, hy in [
                (1,   4,  0),
                (8,  18,  6),
                (15,  6, -6),
                (22, 20,  6),
                (29,  6, -6),
                (37, 18,  0),
                (49,  4,  0),
            ]:
                pose("Head", f, rot_deg=(hp, hy, 0))
                pose("Paw_FL", f, loc=(0, 0.02, 0.015 if hp > 12 else 0.0))
                pose("Paw_FR", f, loc=(0, 0.02, 0.015 if hp < 10 else 0.0))
                pose("Berries", f, rot_deg=(hp * 0.4, 0, hy))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            for f, dz, roll in [
                (1,  0.00,   0),
                (10, 0.09, -12),
                (19, 0.00,   0),
                (28, 0.09,  12),
                (37, 0.00,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(-8 if dz > 0 else 4, 0, roll))
                pose("Head", f, rot_deg=(-10 if dz > 0 else 4, roll, -roll * 0.5))
                pose("Berries", f, loc=(0, 0, dz * 0.5), rot_deg=(0, 0, -roll * 1.5))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_hedgehog, None, bones, weights, anims, fallback_bone="Body")


# ===========================================================================
# 12. AURORA_DEER — 11 bones:
#     Root, Body, Neck, Head (+Antlers/Blooms), Ear_L, Ear_R, Tail,
#     Leg_FL, Leg_FR, Leg_BL, Leg_BR
# ===========================================================================
def rig_aurora_deer():
    bones = [
        ("Root",   None,   (0.0, 0.0, 0.0),      0.10),
        ("Body",   "Root", (0.0, 0.04, 0.36),    0.20),
        ("Neck",   "Body", (0.0, -0.16, 0.46),   0.26),
        ("Head",   "Neck", (0.0, -0.25, 0.74),   0.24),
        ("Ear_L",  "Head", (-0.14, -0.24, 0.85), 0.10),
        ("Ear_R",  "Head", (0.14, -0.24, 0.85),  0.10),
        ("Tail",   "Body", (0.0, 0.34, 0.44),    0.10),
        ("Leg_FL", "Body", (-0.11, -0.15, 0.30), 0.24),
        ("Leg_FR", "Body", (0.11, -0.15, 0.30),  0.24),
        ("Leg_BL", "Body", (-0.115, 0.22, 0.30), 0.24),
        ("Leg_BR", "Body", (0.115, 0.22, 0.30),  0.24),
    ]

    def weights(name, co):
        if name == "Ear_-1":
            return "Ear_L"
        if name == "Ear_1":
            return "Ear_R"
        if name == "Tail":
            return "Tail"
        if name == "Neck":
            t = max(0.0, min(1.0, (co.z - 0.46) / 0.28))
            return {"Body": (1.0 - t) * 0.45, "Neck": 0.55 + 0.45 * (1.0 - abs(t - 0.5)), "Head": t * 0.45}
        if name.startswith(("Head", "Snout", "Nose", "Eye_", "Emissive_ForeheadGem", "Antler", "Emissive_Bloom", "Emissive_Star")):
            return "Head"
        if name in ("Leg_-0.11_-0.15", "Hoof_-0.11_-0.15"):
            return "Leg_FL"
        if name in ("Leg_+0.11_-0.15", "Hoof_+0.11_-0.15"):
            return "Leg_FR"
        if name in ("Leg_-0.12_+0.22", "Hoof_-0.12_+0.22"):
            return "Leg_BL"
        if name in ("Leg_+0.12_+0.22", "Hoof_+0.12_+0.22"):
            return "Leg_BR"
        return "Body"

    def anims(arm):
        def idle(pose, end):
            for f, dz, ny, hy, er, tl in [
                (1,  0.00,  0,   0,  0,  0),
                (16, 0.015, 6,  10, 10, 12),
                (31, 0.00,  0,   0,  0,  0),
                (46, 0.015,-6, -10, -8,-12),
                (61, 0.00,  0,   0,  0,  0),
            ]:
                pose("Body", f, loc=(0, 0, dz))
                pose("Neck", f, rot_deg=(2 * math.sin(f * 0.1), ny, 0))
                pose("Head", f, rot_deg=(-2, hy, hy * 0.3))
                pose("Ear_L", f, rot_deg=(0, 0, er))
                pose("Ear_R", f, rot_deg=(0, 0, -er))
                pose("Tail", f, rot_deg=(0, tl, tl * 0.5))
        add_nla_action(arm, "Idle", 61, idle)

        def walk(pose, end):
            # Graceful diagonal 4-legged deer trot!
            for f, dz, sw, np in [
                (1,  0.00,  26,  4),
                (8,  0.04,   0, -3),
                (16, 0.00, -26,  4),
                (23, 0.04,   0, -3),
                (31, 0.00,  26,  4),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(np * 0.5, 0, sw * 0.12))
                pose("Neck", f, rot_deg=(np, 0, 0))
                pose("Head", f, rot_deg=(-np * 0.8, 0, 0))
                pose("Leg_FL", f, rot_deg=(-sw, 0, 0))
                pose("Leg_BR", f, rot_deg=(-sw, 0, 0))
                pose("Leg_FR", f, rot_deg=(sw, 0, 0))
                pose("Leg_BL", f, rot_deg=(sw, 0, 0))
                pose("Tail", f, rot_deg=(-8, sw * 0.6, 0))
        add_nla_action(arm, "Walk", 31, walk)

        def interact(pose, end):
            # Graceful drinking water / nuzzling flowers neck bow!
            for f, neck_p, head_p, ear_f, tail in [
                (1,   0,   0,   0,  0),
                (14, 34,  18, -12,  8),
                (26, 38,  22, -14, -8),
                (38, 32,  14, -10,  8),
                (49,  0,   0,   0,  0),
            ]:
                pose("Neck", f, rot_deg=(neck_p, 0, 0))
                pose("Head", f, rot_deg=(head_p, 0, 0))
                pose("Ear_L", f, rot_deg=(0, 0, ear_f))
                pose("Ear_R", f, rot_deg=(0, 0, -ear_f))
                pose("Tail", f, rot_deg=(0, tail, 0))
        add_nla_action(arm, "Interact", 49, interact)

        def happy(pose, end):
            # Majestic celestial prancing leap!
            for f, dz, bp, fl, fr, np in [
                (1,  0.00,   0,   0,   0,   0),
                (10, 0.11, -12, -38, -24, -10),
                (19, 0.00,   4,   6,   6,   4),
                (28, 0.11, -12, -24, -38, -10),
                (37, 0.00,   0,   0,   0,   0),
            ]:
                pose("Body", f, loc=(0, 0, dz), rot_deg=(bp, 0, 0))
                pose("Neck", f, rot_deg=(np, 0, 0))
                pose("Head", f, rot_deg=(np * 0.6, 0, 8 if f == 10 else (-8 if f == 28 else 0)))
                pose("Leg_FL", f, rot_deg=(fl, 0, 0))
                pose("Leg_FR", f, rot_deg=(fr, 0, 0))
                pose("Leg_BL", f, rot_deg=(-fl * 0.4, 0, 0))
                pose("Leg_BR", f, rot_deg=(-fr * 0.4, 0, 0))
                pose("Tail", f, rot_deg=(-16, 18 if dz > 0 else 0, 0))
        add_nla_action(arm, "Happy", 37, happy)

    return run_rig_pipeline(b7.build_aurora_deer, None, bones, weights, anims, fallback_bone="Body")


def main():
    orig_export = mc.export_glb
    mc.export_glb = _capture_export_glb
    results = []
    try:
        for fn in (
            rig_cat,
            rig_capybara,
            rig_frog,
            rig_mole,
            rig_star_owl,
            rig_snail,
            rig_ladybug,
            rig_sparrow,
            rig_squirrel,
            rig_blue_butterfly,
            rig_hedgehog,
            rig_aurora_deer,
        ):
            results.append(fn())
    finally:
        mc.export_glb = orig_export

    print(f"\n=== RIGGED ALL {len(results)} ANIMALS SUCCESSFULLY ===")


if __name__ == "__main__":
    main()

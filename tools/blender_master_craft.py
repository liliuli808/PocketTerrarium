"""
Pocket Terrarium — Master High-Craft Stop-Motion Clay Sculpting Library (Blender 4.2 MCP)
Safe for live Blender Lab MCP: NEVER calls read_factory_settings().
Uses bmesh organic sculpting, tapered curved tubes, scalloped foliage, layered clay petals,
hemisphere ray-traced Vertex AO (COLOR_0), and Cycles AgX studio verification renders.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

OUT_MODEL_DIR = "/home/jichi/PocketTerrarium/assets/models"
OUT_ICON_DIR = "/home/jichi/PocketTerrarium/assets/icons"
PREVIEW_DIR = "/home/jichi/.gemini/antigravity/brain/c3d5b028-9f0d-4a44-9c5c-30efddc96c1b/scratch/blender_previews"

os.makedirs(OUT_MODEL_DIR, exist_ok=True)
os.makedirs(OUT_ICON_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)


def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0):
    hex_str = hex_str.lstrip("#")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def clean_scene_keep_mcp():
    """Safely clear all scene objects & orphan datablocks without unloading Blender Lab MCP."""
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        if col.users == 0 or col != bpy.context.scene.collection:
            try:
                bpy.data.collections.remove(col)
            except Exception:
                pass
    for block_coll in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.curves):
        for item in list(block_coll):
            if item.users == 0:
                block_coll.remove(item)


def make_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.78,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    coat: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_linear_rgba(hex_color, alpha)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        if coat > 0.0:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = 0.08
        elif roughness < 0.25:
            bsdf.inputs["Coat Weight"].default_value = 0.55
            bsdf.inputs["Coat Roughness"].default_value = 0.06
    if alpha < 0.99:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(emission_hex, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def link_mesh_obj(name: str, bm: bmesh.types.BMesh, mat, loc=(0, 0, 0), smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(loc)
    if mat is not None:
        obj.data.materials.append(mat)
    return obj


def set_smooth(obj, smooth=True):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = smooth


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)


def add_clay_wobble(obj, amp: float = 0.014, freq: float = 4.0, seed: int = 1, lock_bottom: bool = True):
    mesh = obj.data
    if not mesh.vertices:
        return
    min_z = min(v.co.z for v in mesh.vertices)
    rng = random.Random(seed)
    ox, oy, oz = rng.uniform(0, 12), rng.uniform(0, 12), rng.uniform(0, 12)
    for v in mesh.vertices:
        p = v.co
        n = (
            math.sin(p.x * freq + ox) * math.cos(p.y * freq + oy)
            + math.sin(p.z * freq * 1.15 + oz) * 0.5
        )
        factor = 1.0
        if lock_bottom and (p.z - min_z) < 0.06:
            factor = max(0.0, (p.z - min_z) / 0.06)
        v.co += v.normal * (n * amp * factor)
    mesh.update()


def add_sphere(name, radius, loc, mat, scale=(1, 1, 1), rot=(0, 0, 0), segs=16, rings=10, wobble=0.0, seed=1):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    rot_m = Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    scl_m = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    bmesh.ops.transform(bm, matrix=rot_m @ scl_m, verts=bm.verts)
    obj = link_mesh_obj(name, bm, mat, loc=loc, smooth=True)
    if wobble > 0.0:
        add_clay_wobble(obj, amp=wobble, freq=4.5, seed=seed, lock_bottom=False)
    return obj


def add_ico(name, radius, loc, mat, scale=(1, 1, 1), rot=(0, 0, 0), subdiv=2, wobble=0.018, seed=1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    rot_m = Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    scl_m = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    bmesh.ops.transform(bm, matrix=rot_m @ scl_m, verts=bm.verts)
    obj = link_mesh_obj(name, bm, mat, loc=loc, smooth=True)
    if wobble > 0.0:
        add_clay_wobble(obj, amp=wobble, freq=4.8, seed=seed, lock_bottom=False)
    return obj


def add_box(name, size, loc, mat, rot=(0, 0, 0), bevel_w=0.025, bevel_segs=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    scl_m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=scl_m, verts=bm.verts)
    if bevel_w > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_w,
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    rot_m = Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=rot_m, verts=bm.verts)
    return link_mesh_obj(name, bm, mat, loc=loc, smooth=True)


def add_cyl(name, r1, r2, height, loc, mat, segs=16, rot=(0, 0, 0), bevel_w=0.02, bevel_segs=2):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r1,
        radius2=r2,
        depth=height,
    )
    if bevel_w > 0.0:
        cap_edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-4]
        if cap_edges:
            bmesh.ops.bevel(
                bm,
                geom=cap_edges,
                offset=bevel_w,
                segments=bevel_segs,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
    rot_m = Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=rot_m, verts=bm.verts)
    return link_mesh_obj(name, bm, mat, loc=loc, smooth=True)


def add_tube(name, points_radii, mat, segs=10, cap_start=True, cap_end=True, twist_wobble=0.0, seed=1):
    """Build a smooth tapered curved organic tube along [(Vector(x,y,z), radius), ...]."""
    bm = bmesh.new()
    rings = []
    rng = random.Random(seed)
    n = len(points_radii)
    prev_up = Vector((0, 0, 1))

    for idx, (pt, rad) in enumerate(points_radii):
        p = Vector(pt)
        if idx == 0:
            tangent = (Vector(points_radii[1][0]) - p).normalized()
        elif idx == n - 1:
            tangent = (p - Vector(points_radii[idx - 1][0])).normalized()
        else:
            tangent = (Vector(points_radii[idx + 1][0]) - Vector(points_radii[idx - 1][0])).normalized()
        if tangent.length_squared < 1e-6:
            tangent = Vector((0, 0, 1))

        ref = prev_up if abs(tangent.dot(prev_up)) < 0.92 else Vector((1, 0, 0))
        side_x = tangent.cross(ref).normalized()
        side_y = side_x.cross(tangent).normalized()
        prev_up = side_y

        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            r_mod = rad * (1.0 + (rng.uniform(-twist_wobble, twist_wobble) if twist_wobble > 0 else 0.0))
            v_pos = p + (side_x * math.cos(a) + side_y * math.sin(a)) * r_mod
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for ri in range(n - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))

    if cap_start and points_radii[0][1] > 0.002:
        bm.faces.new(list(reversed(rings[0])))
    if cap_end and points_radii[-1][1] > 0.002:
        bm.faces.new(rings[-1])

    return link_mesh_obj(name, bm, mat, loc=(0, 0, 0), smooth=True)


def add_lathe(name, profile_rz, loc, mat, segs=18, cap_bottom=True, cap_top=True, lobe_count=0, lobe_amp=0.0):
    """Revolved profile [(r, z), ...], optionally with scalloped lobes (great for pine tiers, umbrellas, hot air balloons!)."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            r_eff = r
            if lobe_count > 0 and lobe_amp != 0.0 and r > 0.01:
                r_eff = r * (1.0 + lobe_amp * math.cos(a * lobe_count))
            ring.append(bm.verts.new((math.cos(a) * r_eff, math.sin(a) * r_eff, z)))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))

    if cap_bottom and profile_rz[0][0] > 0.002:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile_rz[-1][0] > 0.002:
        bm.faces.new(rings[-1])

    return link_mesh_obj(name, bm, mat, loc=loc, smooth=True)


def add_torus(name, major_r, minor_r, loc, mat, maj_segs=22, min_segs=10, scale=(1, 1, 1), rot=(0, 0, 0)):
    bm = bmesh.new()
    rings = []
    for i in range(maj_segs):
        a = (i / maj_segs) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(min_segs):
            b = (j / min_segs) * math.tau
            cb, sb = math.cos(b), math.sin(b)
            rr = major_r + minor_r * cb
            ring.append(bm.verts.new((ca * rr, sa * rr, minor_r * sb)))
        rings.append(ring)

    for i in range(maj_segs):
        ni = (i + 1) % maj_segs
        for j in range(min_segs):
            nj = (j + 1) % min_segs
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))

    rot_m = Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    scl_m = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    bmesh.ops.transform(bm, matrix=rot_m @ scl_m, verts=bm.verts)
    return link_mesh_obj(name, bm, mat, loc=loc, smooth=True)


def add_hex_prism(name, r_bot, r_top, height, z_center, mat, bevel_w=0.04, bevel_segs=2):
    return add_cyl(name, r_bot, r_top, height, (0, 0, z_center), mat, segs=6, rot=(0, 0, 30), bevel_w=bevel_w, bevel_segs=bevel_segs)


def add_hanging_lantern(prefix, top_pos, m_metal, m_glow, scale=1.0):
    """Storybook miniature glowing golden brass lantern dangling from tree/house."""
    px, py, pz = top_pos
    add_cyl(f"{prefix}_Cord", 0.008 * scale, 0.008 * scale, 0.14 * scale, (px, py, pz - 0.07 * scale), m_metal, segs=6, bevel_w=0.0)
    add_cyl(f"{prefix}_Cap", 0.062 * scale, 0.020 * scale, 0.045 * scale, (px, py, pz - 0.155 * scale), m_metal, segs=10, bevel_w=0.005, bevel_segs=1)
    add_cyl(f"Emissive_{prefix}_Glass", 0.044 * scale, 0.048 * scale, 0.095 * scale, (px, py, pz - 0.215 * scale), m_glow, segs=10, bevel_w=0.008, bevel_segs=1)
    add_cyl(f"{prefix}_Base", 0.042 * scale, 0.056 * scale, 0.028 * scale, (px, py, pz - 0.272 * scale), m_metal, segs=10, bevel_w=0.004, bevel_segs=1)


# ============================================================
# Hemisphere Vertex Ambient Occlusion + GLB Export + Studio Preview
# ============================================================
def _hemisphere_dirs(n: int = 20):
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        z = (i + 0.5) / n
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * i
        dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)).normalized())
    return dirs


HEMI_DIRS = _hemisphere_dirs(20)


def bake_vertex_ao(ground_plane_z: float = 0.0, ao_strength: float = 0.62, max_dist: float = 0.72):
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]

    for obj in meshes:
        mesh = obj.data
        if not mesh.vertices:
            continue

        is_emissive = obj.name.startswith("Emissive_")
        is_transparent = False
        if mesh.materials and mesh.materials[0] and mesh.materials[0].blend_method == "BLEND":
            is_transparent = True

        col_attr = mesh.color_attributes.get("Col")
        if col_attr is None:
            col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        mesh.color_attributes.active_color = col_attr

        if is_emissive or is_transparent:
            for loop_idx in range(len(mesh.loops)):
                col_attr.data[loop_idx].color = (1.0, 1.0, 1.0, 1.0)
            mesh.update()
            continue

        mw = obj.matrix_world
        mw_n = mw.to_3x3().inverted_safe().transposed()
        vert_colors = []

        for v in mesh.vertices:
            wp = mw @ v.co
            wn = (mw_n @ v.normal).normalized()
            if wn.length_squared < 0.01:
                wn = Vector((0, 0, 1))
            up = Vector((0, 0, 1)) if abs(wn.z) < 0.92 else Vector((1, 0, 0))
            tx = up.cross(wn).normalized()
            ty = wn.cross(tx).normalized()

            occ = 0.0
            origin = wp + wn * 0.012
            for d_local in HEMI_DIRS:
                d_world = (tx * d_local.x + ty * d_local.y + wn * d_local.z).normalized()
                hit_ground = False
                if ground_plane_z is not None and d_world.z < -0.05 and wp.z >= ground_plane_z:
                    t_g = (ground_plane_z - origin.z) / d_world.z
                    if 0.0 < t_g < max_dist:
                        occ += (1.0 - t_g / max_dist) * 0.62
                        hit_ground = True
                if not hit_ground:
                    hit, hit_loc, _, _, _, _ = scene.ray_cast(depsgraph, origin, d_world, distance=max_dist)
                    if hit:
                        dist = (hit_loc - origin).length
                        occ += 1.0 - (dist / max_dist) * 0.55

            ao_factor = 1.0 - min(1.0, (occ / len(HEMI_DIRS)) * 1.55) * ao_strength
            height_lift = min(1.0, max(0.0, (wp.z - (ground_plane_z or 0.0)) / 1.4))
            # Soft Pixar clay warmth: cozy warm shadow crevices -> luminous sunlit tops
            sr = min(1.0, ao_factor * (0.91 + 0.11 * height_lift))
            sg = min(1.0, ao_factor * (0.88 + 0.13 * height_lift))
            sb = min(1.0, ao_factor * (0.84 + 0.15 * height_lift))
            vert_colors.append((sr, sg, sb, 1.0))

        for loop in mesh.loops:
            col_attr.data[loop.index].color = vert_colors[loop.vertex_index]
        mesh.update()


def count_scene_tris():
    total = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.triangulate(bm, faces=bm.faces)
            total += len(bm.faces)
            bm.free()
    return total


def render_studio_image(out_path: str, res_x=256, res_y=256, samples=24, transparent=True, cam_dist=2.1, cam_z_offset=0.0, yaw_deg=26.0, pitch_deg=24.0, bg_hex="#F4E7EC"):
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    if not meshes:
        return

    bpy.context.view_layer.update()
    mn = Vector((999, 999, 999))
    mx = Vector((-999, -999, -999))
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wc = mw @ v.co
            mn.x, mn.y, mn.z = min(mn.x, wc.x), min(mn.y, wc.y), min(mn.z, wc.z)
            mx.x, mx.y, mx.z = max(mx.x, wc.x), max(mx.y, wc.y), max(mx.z, wc.z)

    center = (mn + mx) * 0.5 + Vector((0, 0, cam_z_offset))
    extent = max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, 0.5)
    dist = extent * cam_dist

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    prev_use_nodes = scene.use_nodes
    if transparent:
        scene.use_nodes = False
    scene.render.film_transparent = transparent
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("CraftStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hex_to_linear_rgba(bg_hex, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    cam_data = bpy.data.cameras.new("CraftCam")
    cam_data.lens = 58
    cam_obj = bpy.data.objects.new("CraftCam", cam_data)
    scene.collection.objects.link(cam_obj)

    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    cam_offset = Vector((
        math.sin(yaw) * math.cos(pitch),
        -math.cos(yaw) * math.cos(pitch),
        math.sin(pitch),
    )) * dist
    cam_obj.location = center + cam_offset
    cam_obj.rotation_euler = (center - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    def add_area(name, loc, energy, size, color_hex):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy * (extent / 1.5) ** 2
        ldata.size = size * (extent / 1.5)
        ldata.color = hex_to_linear_rgba(color_hex)[:3]
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = center + Vector(loc) * (extent / 1.5)
        lobj.rotation_euler = (center - lobj.location).normalized().to_track_quat("-Z", "Y").to_euler()
        return lobj

    l1 = add_area("Key", (2.6, -2.8, 3.8), 115.0, 2.4, "#FFF2DF")
    l2 = add_area("Fill", (-3.2, -1.6, 2.2), 48.0, 2.8, "#DCEAFF")
    l3 = add_area("Rim", (-0.8, 3.4, 2.8), 64.0, 2.2, "#FFE6C8")

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)

    for tmp in (cam_obj, l1, l2, l3):
        bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.worlds.remove(world, do_unlink=True)
    scene.use_nodes = prev_use_nodes


def export_glb(
    filename: str,
    ground_to_zero: bool = True,
    max_radius: float = 0.88,
    max_tris: int = 5800,
    ao_ground_z: float = 0.0,
    icon_name: str = None,
    icon_cam_dist: float = 1.95,
    icon_yaw: float = 26.0,
    icon_pitch: float = 24.0,
    preview_name: str = None,
    preview_yaw: float = 22.0,
    preview_pitch: float = 20.0,
):
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No meshes to export for {filename}")

    tris = count_scene_tris()
    if tris > max_tris:
        ratio = max(0.45, (max_tris * 0.94) / tris)
        for obj in meshes:
            if not obj.name.startswith("Emissive_"):
                mod = obj.modifiers.new("Decimate", "DECIMATE")
                mod.ratio = ratio
                apply_modifiers(obj)
                set_smooth(obj)

    bpy.context.view_layer.update()
    min_z = 999.0
    max_r = 0.0
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wc = mw @ v.co
            min_z = min(min_z, wc.z)
            max_r = max(max_r, math.hypot(wc.x, wc.y))

    if max_radius > 0 and max_r > max_radius:
        s = max_radius / max_r
        for obj in meshes:
            obj.location.x *= s
            obj.location.y *= s
            obj.scale *= Vector((s, s, 1.0))
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            obj.select_set(False)

    if ground_to_zero and abs(min_z) > 1e-4:
        for obj in meshes:
            obj.location.z -= min_z

    bake_vertex_ao(ground_plane_z=ao_ground_z, ao_strength=0.62, max_dist=0.72)

    if icon_name:
        render_studio_image(
            os.path.join(OUT_ICON_DIR, icon_name),
            res_x=192,
            res_y=192,
            samples=22,
            transparent=True,
            cam_dist=icon_cam_dist,
            yaw_deg=icon_yaw,
            pitch_deg=icon_pitch,
        )

    if preview_name:
        render_studio_image(
            os.path.join(PREVIEW_DIR, preview_name),
            res_x=384,
            res_y=384,
            samples=24,
            transparent=False,
            cam_dist=1.85,
            yaw_deg=preview_yaw,
            pitch_deg=preview_pitch,
            bg_hex="#EADAE6",
        )

    # In-place mesh consolidation & Vertex-Color baking for ultra-low draw calls (1-3 meshes per GLB!)
    import optimize_all_glbs as opt_mod
    opt_info = opt_mod.consolidate_live_scene(filename)

    final_tris = count_scene_tris()
    out_path = os.path.join(OUT_MODEL_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_attributes=True,
        export_vertex_color="ACTIVE",
        export_texcoords=False,
    )
    return {"file": filename, "tris": final_tris, "opt": opt_info}

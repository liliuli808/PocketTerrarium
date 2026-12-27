"""
Pocket Terrarium — Cozy Toy-Clay Diorama Asset & 3D Icon Pipeline (Blender 4.2)
Generates:
  1. 15 formal .glb assets in assets/models/ with:
     - Full-hex double-layer soil/grass/water terrain tiles (cohesive diorama island)
     - High-detail storybook clay cabin (individual roof tiles, beams, mullions, fence)
     - Clustered pine grove, plump sleeping orange cat, big-eyed frog, glowing blue mushrooms
     - Baked hemisphere ray-traced Vertex Ambient Occlusion (COLOR_0) for soft crevice shadows
  2. 8 transparent 3D studio-rendered PNG UI icons (192x192) in assets/icons/ via Cycles CPU.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_MODEL_DIR = "/home/jichi/PocketTerrarium/assets/models"
OUT_ICON_DIR = "/home/jichi/PocketTerrarium/assets/icons"
os.makedirs(OUT_MODEL_DIR, exist_ok=True)
os.makedirs(OUT_ICON_DIR, exist_ok=True)

MAX_TRIS_PER_ITEM = 1950


def hex_to_linear_rgba(hex_str: str, alpha: float = 1.0):
    hex_str = hex_str.lstrip("#")
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0

    def srgb_to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), alpha)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.78,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = hex_to_linear_rgba(hex_color, alpha)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and roughness < 0.25:
        bsdf.inputs["Coat Weight"].default_value = 0.55
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    if alpha < 0.99:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_linear_rgba(emission_hex, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def set_smooth(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def add_clay_wobble(obj, amp: float = 0.015, freq: float = 3.5, seed: int = 1, lock_bottom: bool = True):
    mesh = obj.data
    verts = mesh.vertices
    if not verts:
        return
    min_z = min(v.co.z for v in verts)
    rng = random.Random(seed)
    ox, oy, oz = rng.uniform(0, 10), rng.uniform(0, 10), rng.uniform(0, 10)
    for v in verts:
        p = v.co
        n = (
            math.sin(p.x * freq + ox) * math.cos(p.y * freq + oy)
            + math.sin(p.z * freq * 1.2 + oz) * 0.5
        )
        factor = 1.0
        if lock_bottom and (p.z - min_z) < 0.06:
            factor = max(0.0, (p.z - min_z) / 0.06)
        v.co += v.normal * (n * amp * factor)
    mesh.update()


def add_uv_sphere(name, radius, loc, mat, scale=(1, 1, 1), rot=(0, 0, 0), segs=14, rings=9):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_ico_clay(name, radius, loc, mat, scale=(1, 1, 1), rot=(0, 0, 0), subdiv=2, wobble=0.02, seed=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if wobble > 0:
        add_clay_wobble(obj, amp=wobble, freq=4.2, seed=seed, lock_bottom=False)
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_beveled_cyl(name, r1, r2, height, loc, mat, verts=14, bevel_w=0.04, bevel_segs=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts,
        radius1=r1,
        radius2=r2,
        depth=height,
        location=loc,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel_w > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = bevel_segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32)
        apply_modifiers(obj)
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_beveled_box(name, size, loc, mat, bevel_w=0.04, bevel_segs=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel_w > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = bevel_segs
        mod.limit_method = "ANGLE"
        apply_modifiers(obj)
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_torus(name, major_r, minor_r, loc, mat, maj_segs=18, min_segs=8, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=maj_segs,
        minor_segments=min_segs,
        location=loc,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_lathe(name, profile_rz, loc, mat, segs=14, cap_bottom=True, cap_top=True):
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segs):
            a = (i / segs) * math.tau
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_bottom and profile_rz[0][0] > 0.001:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile_rz[-1][0] > 0.001:
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_hex_prism(name, r_bot, r_top, height, z_center, mat, bevel_w=0.05, bevel_segs=2):
    """Pointy-top beveled hexagonal slab aligned with Godot HexMath (vertices on +/-Y -> Godot +/-Z)."""
    return add_beveled_cyl(
        name,
        r1=r_bot,
        r2=r_top,
        height=height,
        loc=(0, 0, z_center),
        mat=mat,
        verts=6,
        bevel_w=bevel_w,
        bevel_segs=bevel_segs,
        rot=(0, 0, 30),
    )


def _hemisphere_dirs(n: int = 18):
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        z = (i + 0.5) / n
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * i
        dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)).normalized())
    return dirs


HEMI_DIRS = _hemisphere_dirs(18)


def bake_vertex_ao(ground_plane_z: float = 0.0, ao_strength: float = 0.52, max_dist: float = 0.65):
    """
    Fast, seam-free hemisphere ray-traced Vertex Ambient Occlusion + subtle height warmth.
    Writes COLOR_0 attribute exported directly into GLB for instant soft crevice shadows in Godot.
    """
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
        if obj.data.materials:
            m0 = obj.data.materials[0]
            if m0 and m0.blend_method == "BLEND":
                is_transparent = True

        # Ensure byte color attribute on corners
        col_attr = mesh.color_attributes.get("Col")
        if col_attr is None:
            col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        mesh.color_attributes.active_color = col_attr

        if is_emissive or is_transparent:
            for loop_idx in range(len(mesh.loops)):
                col_attr.data[loop_idx].color = (1.0, 1.0, 1.0, 1.0)
            continue

        mw = obj.matrix_world
        mw_n = mw.to_3x3().inverted_safe().transposed()

        vert_colors = []
        for v in mesh.vertices:
            wp = mw @ v.co
            wn = (mw_n @ v.normal).normalized()
            if wn.length_squared < 0.01:
                wn = Vector((0, 0, 1))

            # Build orthonormal tangent frame around normal
            up = Vector((0, 0, 1)) if abs(wn.z) < 0.92 else Vector((1, 0, 0))
            tx = up.cross(wn).normalized()
            ty = wn.cross(tx).normalized()

            occ = 0.0
            origin = wp + wn * 0.012
            for d_local in HEMI_DIRS:
                d_world = (tx * d_local.x + ty * d_local.y + wn * d_local.z).normalized()
                # Check analytical ground plane occlusion
                hit_ground = False
                if ground_plane_z is not None and d_world.z < -0.05 and wp.z >= ground_plane_z:
                    t_g = (ground_plane_z - origin.z) / d_world.z
                    if 0.0 < t_g < max_dist:
                        occ += (1.0 - t_g / max_dist) * 0.65
                        hit_ground = True
                if not hit_ground:
                    hit, hit_loc, _, _, _, _ = scene.ray_cast(depsgraph, origin, d_world, distance=max_dist)
                    if hit:
                        dist = (hit_loc - origin).length
                        occ += 1.0 - (dist / max_dist) * 0.55

            ao_factor = 1.0 - min(1.0, (occ / len(HEMI_DIRS)) * 1.65) * ao_strength
            # Subtle warm-bottom to bright-top vertical clay shading
            height_lift = min(1.0, max(0.0, (wp.z - (ground_plane_z or 0.0)) / 1.25))
            shade_r = min(1.0, ao_factor * (0.90 + 0.12 * height_lift))
            shade_g = min(1.0, ao_factor * (0.87 + 0.14 * height_lift))
            shade_b = min(1.0, ao_factor * (0.82 + 0.16 * height_lift))
            vert_colors.append((shade_r, shade_g, shade_b, 1.0))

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


def render_item_icon(icon_filename: str, cam_dist: float = 2.75, cam_z_offset: float = 0.0, yaw_deg: float = 28.0, pitch_deg: float = 26.0):
    """Render a crisp transparent 192x192 studio 3D clay icon using Cycles CPU."""
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    if not meshes:
        return

    # Compute visual bounding sphere center & size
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

    # Setup transparent Cycles render
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.film_transparent = True
    scene.render.resolution_x = 192
    scene.render.resolution_y = 192
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "AgX"

    # Soft studio world ambient
    world = bpy.data.worlds.new("IconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hex_to_linear_rgba("#FFF4EA", 1.0)
    bg.inputs["Strength"].default_value = 0.85

    # Camera looking at object center from cozy 3/4 isometric angle
    cam_data = bpy.data.cameras.new("IconCam")
    cam_data.lens = 58
    cam_obj = bpy.data.objects.new("IconCam", cam_data)
    scene.collection.objects.link(cam_obj)
    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    cam_offset = Vector((
        math.sin(yaw) * math.cos(pitch),
        -math.cos(yaw) * math.cos(pitch),
        math.sin(pitch),
    )) * dist
    cam_obj.location = center + cam_offset
    direction = (center - cam_obj.location).normalized()
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    # Warm key + cool fill + rim area lights
    def add_area(name, loc, energy, size, color_hex):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = hex_to_linear_rgba(color_hex)[:3]
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = center + Vector(loc)
        lobj.rotation_euler = (center - lobj.location).normalized().to_track_quat("-Z", "Y").to_euler()
        return lobj

    l1 = add_area("Key", (2.4, -2.8, 3.6), 95.0, 2.2, "#FFF4E3")
    l2 = add_area("Fill", (-3.0, -1.6, 2.0), 42.0, 2.6, "#DCEEFF")
    l3 = add_area("Rim", (-0.8, 3.2, 2.6), 55.0, 2.0, "#FFEBD2")

    out_path = os.path.join(OUT_ICON_DIR, icon_filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)

    # Clean temporary studio nodes so GLB export stays pure
    for tmp in (cam_obj, l1, l2, l3):
        bpy.data.objects.remove(tmp, do_unlink=True)
    print(f"  [ICON] {icon_filename}")


def normalize_and_export(
    filename: str,
    ground_to_zero: bool = True,
    max_radius: float = 0.78,
    max_tris: int = MAX_TRIS_PER_ITEM,
    ao_ground_z: float = 0.0,
    icon_name: str = None,
    icon_cam_dist: float = 1.95,
    icon_yaw: float = 28.0,
    icon_pitch: float = 28.0,
):
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No meshes to export for {filename}")

    tris = count_scene_tris()
    if tris > max_tris:
        ratio = max(0.38, (max_tris * 0.94) / tris)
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

    if max_r > max_radius and max_radius > 0:
        s = max_radius / max_r
        for obj in meshes:
            obj.location.x *= s
            obj.location.y *= s
            obj.scale *= Vector((s, s, 1.0))
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    if ground_to_zero and abs(min_z) > 1e-4:
        for obj in meshes:
            obj.location.z -= min_z

    # Bake hemisphere ray-traced Vertex AO BEFORE export
    bake_vertex_ao(ground_plane_z=ao_ground_z, ao_strength=0.66, max_dist=0.72)

    # Render crisp 3D UI icon if requested
    if icon_name:
        render_item_icon(icon_name, cam_dist=icon_cam_dist, yaw_deg=icon_yaw, pitch_deg=icon_pitch)

    final_min_z = 999.0
    final_max_z = -999.0
    final_max_r = 0.0
    bpy.context.view_layer.update()
    for obj in meshes:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wc = mw @ v.co
            final_min_z = min(final_min_z, wc.z)
            final_max_z = max(final_max_z, wc.z)
            final_max_r = max(final_max_r, math.hypot(wc.x, wc.y))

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
        export_texcoords=False,
    )
    print(f"  [GLB]  {filename:20s} | tris={final_tris:4d} | r={final_max_r:.2f} | z=[{final_min_z:.3f}, {final_max_z:.3f}]")


# ============================================================
# 0. Cozy Double-Layer Hex Tile (Rich Earth Wall + Velvety Moss-Green Top, Z_top = 0.0)
#    Named TileSoilBottom + TileTopCap so terrain items cleanly replace TileTopCap
# ============================================================
def build_hex_tile():
    clear_scene()
    m_soil_side = make_mat("TileSoilBody", "#6E4A30", roughness=0.92)
    m_top_meadow = make_mat("TileTopMeadow", "#6D9C48", roughness=0.84)

    # Thick rich chestnut-earth lower cliff wall (z: -0.44 .. -0.10)
    add_hex_prism("TileSoilBottom", r_bot=0.905, r_top=0.955, height=0.34, z_center=-0.27, mat=m_soil_side, bevel_w=0.055, bevel_segs=2)
    # Velvety plump moss-green top cap (z: -0.12 .. 0.00)
    add_hex_prism("TileTopCap", r_bot=0.95, r_top=0.96, height=0.125, z_center=-0.0625, mat=m_top_meadow, bevel_w=0.044, bevel_segs=2)

    normalize_and_export("hex_tile.glb", ground_to_zero=False, max_radius=0.0, max_tris=600, ao_ground_z=-0.44)


# ============================================================
# 1. soil (暖泥土 — 替换 TileTopCap：温润深棕耕土砖面 + 破土可爱小嫩芽)
# ============================================================
def build_soil():
    clear_scene()
    m_soil = make_mat("SoilRich", "#8A5E3B", roughness=0.90)
    m_soil_top = make_mat("SoilWarmTop", "#A3734B", roughness=0.88)
    m_clod = make_mat("SoilClod", "#694429", roughness=0.92)
    m_pebble = make_mat("SoilPebble", "#9A8F82", roughness=0.76)
    m_sprout = make_mat("SoilSprout", "#66AB48", roughness=0.72)

    # Replaces TileTopCap cleanly (z: -0.12 .. +0.01)
    add_hex_prism("SoilHexCap", r_bot=0.95, r_top=0.955, height=0.13, z_center=-0.055, mat=m_soil, bevel_w=0.042, bevel_segs=2)
    add_ico_clay("SoilMound", 0.44, (0.0, 0.0, 0.03), m_soil_top, scale=(1.25, 1.15, 0.36), subdiv=2, wobble=0.018, seed=11)
    add_ico_clay("Clod1", 0.13, (-0.36, -0.22, 0.02), m_clod, scale=(1.15, 0.92, 0.62), subdiv=1, wobble=0.012, seed=2)
    add_ico_clay("Clod2", 0.11, (0.38, 0.18, 0.02), m_clod, scale=(1.0, 1.12, 0.58), subdiv=1, wobble=0.010, seed=3)
    add_ico_clay("Clod3", 0.09, (0.24, -0.34, 0.01), m_pebble, scale=(1.15, 0.9, 0.60), subdiv=1, wobble=0.008, seed=4)
    # Cute double-leaf sprout
    add_beveled_cyl("SproutStem", 0.036, 0.024, 0.24, (0.0, 0.0, 0.23), m_sprout, verts=8, bevel_w=0.008, bevel_segs=1)
    add_uv_sphere("SproutLeafL", 0.125, (-0.12, 0.0, 0.38), m_sprout, scale=(1.35, 0.68, 0.42), rot=(0, -28, 8), segs=10, rings=6)
    add_uv_sphere("SproutLeafR", 0.115, (0.11, 0.01, 0.36), m_sprout, scale=(1.30, 0.65, 0.40), rot=(0, 30, -10), segs=10, rings=6)

    normalize_and_export("soil.glb", ground_to_zero=False, max_radius=0.965, ao_ground_z=-0.12, icon_name="icon_soil.png", icon_cam_dist=1.85, icon_pitch=24.0)


# ============================================================
# 2. water (小水洼 — 替换 TileTopCap：微下凹晶莹透明池水 + 鹅卵石河床 + 水波)
# ============================================================
def build_water():
    clear_scene()
    m_bed = make_mat("WaterBed", "#3D6A75", roughness=0.88)
    m_sand = make_mat("WaterSand", "#9A8466", roughness=0.86)
    m_stone = make_mat("WaterStone", "#71767A", roughness=0.74)
    m_water = make_mat("WaterClear", "#4BB2C8", roughness=0.05, alpha=0.72)
    m_foam = make_mat("WaterFoam", "#DDF9FF", roughness=0.14, alpha=0.78)

    # Recessed riverbed + translucent turquoise water sitting slightly LOWER than grass tiles (z: -0.12 .. -0.015)
    add_hex_prism("PoolBed", r_bot=0.95, r_top=0.94, height=0.04, z_center=-0.10, mat=m_bed, bevel_w=0.015, bevel_segs=1)
    add_torus("PoolSandRing", 0.56, 0.095, (0.0, 0.0, -0.085), m_sand, maj_segs=16, min_segs=6, scale=(1.0, 0.96, 0.38))
    add_hex_prism("WaterVolume", r_bot=0.955, r_top=0.952, height=0.085, z_center=-0.055, mat=m_water, bevel_w=0.025, bevel_segs=2)
    # Subtle ripples on water surface (z = -0.012)
    add_torus("WaterRipple1", 0.28, 0.014, (0.04, -0.05, -0.012), m_foam, maj_segs=18, min_segs=5, scale=(1.05, 0.95, 0.22))
    add_torus("WaterRipple2", 0.14, 0.011, (0.04, -0.05, -0.011), m_foam, maj_segs=14, min_segs=5, scale=(1.0, 1.0, 0.22))
    # Smooth pebbles resting on the submerged riverbed & bank
    add_ico_clay("WaterRock1", 0.13, (-0.54, -0.26, -0.03), m_stone, scale=(1.2, 0.92, 0.65), subdiv=1, wobble=0.01, seed=7)
    add_ico_clay("WaterRock2", 0.095, (-0.40, -0.40, -0.04), m_stone, scale=(1.05, 1.1, 0.65), subdiv=1, wobble=0.01, seed=8)
    add_ico_clay("WaterRock3", 0.11, (0.52, 0.28, -0.03), m_stone, scale=(1.15, 0.88, 0.65), subdiv=1, wobble=0.01, seed=9)

    normalize_and_export("water.glb", ground_to_zero=False, max_radius=0.965, ao_ground_z=-0.12)

    # Render dedicated ultra-cute 3D water droplet icon (matching reference bottom tray!)
    clear_scene()
    m_drop = make_mat("DropWater", "#5AC4E0", roughness=0.08)
    m_drop_hi = make_mat("DropHighlight", "#EBFBFF", roughness=0.10)
    drop_prof = [(0.01, 0.0), (0.34, 0.12), (0.44, 0.34), (0.40, 0.56), (0.26, 0.78), (0.11, 0.96), (0.01, 1.08)]
    add_lathe("MainDrop", drop_prof, (0, 0, 0), m_drop, segs=18)
    add_uv_sphere("DropSpec", 0.09, (-0.16, -0.28, 0.48), m_drop_hi, scale=(0.65, 0.45, 1.35), rot=(18, -15, 0), segs=10, rings=6)
    add_uv_sphere("SubDrop1", 0.085, (0.46, -0.08, 0.72), m_drop, segs=10, rings=6)
    add_uv_sphere("SubDrop2", 0.06, (-0.44, -0.05, 0.62), m_drop, segs=9, rings=6)
    add_torus("DropSplash", 0.48, 0.042, (0, 0, 0.08), m_drop_hi, maj_segs=18, min_segs=6, scale=(1.0, 1.0, 0.45))
    render_item_icon("icon_water.png", cam_dist=1.85, yaw_deg=18.0, pitch_deg=18.0)


# ============================================================
# 3. rock (鹅卵石 — 深青灰厚重青苔石簇，直接落于草地格面)
# ============================================================
def build_rock():
    clear_scene()
    m_main = make_mat("RockMain", "#666C70", roughness=0.78)
    m_light = make_mat("RockLight", "#7E8488", roughness=0.76)
    m_dark = make_mat("RockDark", "#4E5458", roughness=0.82)
    m_moss = make_mat("RockMoss", "#639644", roughness=0.86)

    add_ico_clay("RockBig", 0.48, (-0.04, 0.05, 0.32), m_main, scale=(1.18, 0.98, 0.76), rot=(4, -6, 18), subdiv=2, wobble=0.032, seed=21)
    add_ico_clay("RockMid", 0.34, (-0.36, -0.24, 0.22), m_light, scale=(1.12, 0.92, 0.74), rot=(-5, 8, -28), subdiv=2, wobble=0.022, seed=22)
    add_ico_clay("RockSmall", 0.25, (0.38, -0.20, 0.16), m_dark, scale=(1.15, 0.95, 0.72), rot=(6, 4, 42), subdiv=2, wobble=0.018, seed=23)
    add_ico_clay("RockTiny", 0.15, (0.14, -0.44, 0.09), m_light, scale=(1.1, 0.9, 0.68), subdiv=1, wobble=0.01, seed=24)
    add_ico_clay("MossCap1", 0.25, (-0.08, 0.04, 0.61), m_moss, scale=(1.25, 1.05, 0.36), subdiv=2, wobble=0.014, seed=25)
    add_uv_sphere("MossTuft2", 0.14, (-0.22, -0.14, 0.15), m_moss, scale=(1.2, 1.0, 0.55), segs=10, rings=6)
    add_uv_sphere("MossTuft3", 0.11, (0.24, -0.06, 0.17), m_moss, scale=(1.1, 1.0, 0.50), segs=9, rings=5)

    normalize_and_export("rock.glb", ground_to_zero=True, max_radius=0.82, icon_name="icon_rock.png", icon_cam_dist=1.80, icon_pitch=22.0)


# ============================================================
# 4. pine (小松树 — 图二同款浓郁森林绿高低松树簇，无多余底座夹层)
# ============================================================
def _add_clay_pine_tree(prefix: str, offset_xy, height_scale: float, m_trunk, m_l1, m_l2, m_l3, seed: int):
    ox, oy = offset_xy
    s = height_scale
    add_beveled_cyl(f"{prefix}_Trunk", 0.13 * s, 0.085 * s, 0.44 * s, (ox, oy, 0.22 * s), m_trunk, verts=9, bevel_w=0.02 * s, bevel_segs=1)
    tier1 = [(0.10 * s, 0.32 * s), (0.44 * s, 0.32 * s), (0.50 * s, 0.38 * s), (0.45 * s, 0.50 * s), (0.28 * s, 0.70 * s), (0.12 * s, 0.80 * s)]
    tier2 = [(0.08 * s, 0.64 * s), (0.37 * s, 0.64 * s), (0.42 * s, 0.71 * s), (0.37 * s, 0.84 * s), (0.22 * s, 1.04 * s), (0.10 * s, 1.13 * s)]
    tier3 = [(0.06 * s, 0.96 * s), (0.28 * s, 0.96 * s), (0.31 * s, 1.03 * s), (0.25 * s, 1.17 * s), (0.11 * s, 1.38 * s), (0.03 * s, 1.47 * s), (0.005, 1.50 * s)]
    t1 = add_lathe(f"{prefix}_T1", tier1, (ox, oy, 0), m_l1, segs=12)
    t2 = add_lathe(f"{prefix}_T2", tier2, (ox, oy, 0), m_l2, segs=12)
    t3 = add_lathe(f"{prefix}_T3", tier3, (ox, oy, 0), m_l3, segs=12)
    add_clay_wobble(t1, amp=0.022 * s, freq=6.0, seed=seed, lock_bottom=False)
    add_clay_wobble(t2, amp=0.018 * s, freq=6.5, seed=seed + 1, lock_bottom=False)
    add_clay_wobble(t3, amp=0.014 * s, freq=7.0, seed=seed + 2, lock_bottom=False)


def build_pine():
    clear_scene()
    m_trunk = make_mat("PineTrunk", "#66402A", roughness=0.88)
    m_l1 = make_mat("PineDark", "#39663D", roughness=0.80)
    m_l2 = make_mat("PineMid", "#4A7D49", roughness=0.78)
    m_l3 = make_mat("PineTop", "#609458", roughness=0.76)

    _add_clay_pine_tree("PineBig", (-0.10, 0.08), 1.12, m_trunk, m_l1, m_l2, m_l3, seed=31)
    _add_clay_pine_tree("PineSmall", (0.34, -0.22), 0.70, m_trunk, m_l1, m_l2, m_l3, seed=36)

    normalize_and_export("pine.glb", ground_to_zero=True, max_radius=0.82, icon_name="icon_pine.png", icon_cam_dist=1.80, icon_pitch=18.0)


# ============================================================
# 5. cabin (小木屋 — 浓郁暖木+立体红陶瓦+人字梁+暖光窗格+栅栏，直落草地)
# ============================================================
def build_cabin():
    clear_scene()
    m_stone = make_mat("CabinStone", "#74716D", roughness=0.84)
    m_wall = make_mat("CabinWallWood", "#C78F5D", roughness=0.82)
    m_beam = make_mat("CabinBeam", "#683F27", roughness=0.86)
    m_roof = make_mat("CabinRoofTile", "#C64B3A", roughness=0.74)
    m_roof_dark = make_mat("CabinRoofRidge", "#A13A2B", roughness=0.78)
    m_door = make_mat("CabinDoor", "#784A2E", roughness=0.84)
    m_brass = make_mat("CabinBrass", "#E8C05E", roughness=0.30, metallic=0.55)
    m_win = make_mat("CabinWinGlow", "#FFDA68", roughness=0.22, emission_hex="#FFA829", emission_strength=1.15)

    # Chunky stone foundation + front doorstep
    add_beveled_box("Foundation", (1.06, 0.96, 0.14), (0.0, 0.06, 0.07), m_stone, bevel_w=0.032, bevel_segs=2)
    add_beveled_box("Doorstep", (0.38, 0.22, 0.08), (-0.14, -0.46, 0.04), m_stone, bevel_w=0.024, bevel_segs=1)

    # Cozy timber cottage body
    add_beveled_box("CabinBody", (0.94, 0.84, 0.62), (0.0, 0.06, 0.42), m_wall, bevel_w=0.048, bevel_segs=2)

    for sx in (-0.45, 0.45):
        for sy in (-0.34, 0.46):
            add_beveled_box(f"Post_{sx}_{sy}", (0.08, 0.08, 0.62), (sx, sy, 0.42), m_beam, bevel_w=0.015, bevel_segs=1)

    bm = bmesh.new()
    y_f, y_b = -0.34, 0.46
    v_fl = bm.verts.new((-0.44, y_f, 0.70))
    v_fr = bm.verts.new((0.44, y_f, 0.70))
    v_ft = bm.verts.new((0.0, y_f, 1.14))
    v_bl = bm.verts.new((-0.44, y_b, 0.70))
    v_br = bm.verts.new((0.44, y_b, 0.70))
    v_bt = bm.verts.new((0.0, y_b, 1.14))
    bm.faces.new((v_fl, v_fr, v_ft))
    bm.faces.new((v_br, v_bl, v_bt))
    bm.faces.new((v_fl, v_ft, v_bt, v_bl))
    bm.faces.new((v_fr, v_br, v_bt, v_ft))
    bm.faces.new((v_fl, v_bl, v_br, v_fr))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    gm = bpy.data.meshes.new("GableWall")
    bm.to_mesh(gm)
    bm.free()
    go = bpy.data.objects.new("GableWall", gm)
    bpy.context.collection.objects.link(go)
    go.data.materials.append(m_wall)
    set_smooth(go)

    add_beveled_box("GableBeamH", (0.86, 0.06, 0.055), (0.0, -0.36, 0.72), m_beam, bevel_w=0.01, bevel_segs=1)
    add_beveled_box("GableBeamV", (0.055, 0.06, 0.36), (0.0, -0.36, 0.90), m_beam, bevel_w=0.01, bevel_segs=1)
    add_beveled_box("GableBeamDL", (0.05, 0.055, 0.24), (-0.16, -0.36, 0.83), m_beam, bevel_w=0.008, bevel_segs=1, rot=(0, 34, 0))
    add_beveled_box("GableBeamDR", (0.05, 0.055, 0.24), (0.16, -0.36, 0.83), m_beam, bevel_w=0.008, bevel_segs=1, rot=(0, -34, 0))

    add_beveled_box("RoofSlabL", (0.82, 1.06, 0.095), (-0.29, 0.06, 0.93), m_roof_dark, bevel_w=0.03, bevel_segs=2, rot=(0, -40, 0))
    add_beveled_box("RoofSlabR", (0.82, 1.06, 0.095), (0.29, 0.06, 0.93), m_roof_dark, bevel_w=0.03, bevel_segs=2, rot=(0, 40, 0))
    add_beveled_cyl("RoofRidge", 0.072, 0.072, 1.08, (0.0, 0.06, 1.20), m_roof_dark, verts=8, bevel_w=0.02, bevel_segs=1, rot=(90, 0, 0))

    for side in (-1, 1):
        for row in range(3):
            t_along = 0.16 + row * 0.22
            rx = side * (0.06 + t_along * math.cos(math.radians(40)))
            rz = 1.18 - t_along * math.sin(math.radians(40))
            add_beveled_box(
                f"RoofTileRow_{side}_{row}",
                (0.21, 1.04, 0.055),
                (rx, 0.06, rz),
                m_roof,
                bevel_w=0.018,
                bevel_segs=1,
                rot=(0, 40 * side, 0),
            )

    add_beveled_box("Chimney", (0.20, 0.20, 0.42), (-0.25, 0.28, 1.18), m_stone, bevel_w=0.028, bevel_segs=1)
    add_beveled_box("ChimneyCap", (0.26, 0.26, 0.07), (-0.25, 0.28, 1.40), m_stone, bevel_w=0.02, bevel_segs=1)

    add_beveled_box("DoorFrame", (0.31, 0.08, 0.40), (-0.15, -0.37, 0.32), m_beam, bevel_w=0.018, bevel_segs=1)
    add_beveled_box("DoorLeaf", (0.23, 0.06, 0.34), (-0.15, -0.385, 0.30), m_door, bevel_w=0.014, bevel_segs=1)
    add_uv_sphere("DoorKnob", 0.024, (-0.07, -0.42, 0.29), m_brass, segs=7, rings=5)

    add_beveled_box("WinFrameF", (0.30, 0.07, 0.28), (0.21, -0.37, 0.44), m_beam, bevel_w=0.015, bevel_segs=1)
    add_beveled_box("Emissive_WinFront", (0.22, 0.05, 0.20), (0.21, -0.39, 0.44), m_win, bevel_w=0.008, bevel_segs=1)
    add_beveled_box("WinMullFH", (0.24, 0.03, 0.028), (0.21, -0.415, 0.44), m_beam, bevel_w=0.004, bevel_segs=1)
    add_beveled_box("WinMullFV", (0.028, 0.03, 0.22), (0.21, -0.415, 0.44), m_beam, bevel_w=0.004, bevel_segs=1)

    add_beveled_box("WinFrameS", (0.07, 0.30, 0.28), (0.47, 0.04, 0.44), m_beam, bevel_w=0.015, bevel_segs=1)
    add_beveled_box("Emissive_WinSide", (0.05, 0.22, 0.20), (0.49, 0.04, 0.44), m_win, bevel_w=0.008, bevel_segs=1)
    add_beveled_box("WinMullSH", (0.03, 0.24, 0.028), (0.515, 0.04, 0.44), m_beam, bevel_w=0.004, bevel_segs=1)
    add_beveled_box("WinMullSV", (0.03, 0.028, 0.22), (0.515, 0.04, 0.44), m_beam, bevel_w=0.004, bevel_segs=1)

    add_beveled_cyl("FencePost1", 0.032, 0.028, 0.20, (-0.54, -0.38, 0.12), m_beam, verts=7, bevel_w=0.008, bevel_segs=1)
    add_beveled_cyl("FencePost2", 0.032, 0.028, 0.19, (-0.39, -0.52, 0.115), m_beam, verts=7, bevel_w=0.008, bevel_segs=1)
    add_beveled_box("FenceRail", (0.24, 0.035, 0.038), (-0.465, -0.45, 0.15), m_beam, bevel_w=0.008, bevel_segs=1, rot=(0, 0, -44))

    normalize_and_export("cabin.glb", ground_to_zero=True, max_radius=0.84, icon_name="icon_cabin.png", icon_cam_dist=1.78, icon_yaw=32.0, icon_pitch=20.0)


# ============================================================
# 6. campfire (小篝火 — 围石 + 交叉厚木柴 + 炽热双层火焰，直落草地)
# ============================================================
def build_campfire():
    clear_scene()
    m_stone1 = make_mat("FireStone1", "#7D7B76", roughness=0.80)
    m_stone2 = make_mat("FireStone2", "#65635E", roughness=0.82)
    m_log = make_mat("FireLog", "#6A4229", roughness=0.88)
    m_ember = make_mat("FireEmber", "#DC4D28", roughness=0.60, emission_hex="#FF6624", emission_strength=1.4)
    m_flame_out = make_mat("FlameOuter", "#FF8624", roughness=0.22, emission_hex="#FF821C", emission_strength=1.6)
    m_flame_in = make_mat("FlameInner", "#FFF29C", roughness=0.18, emission_hex="#FFF294", emission_strength=2.4)

    for i in range(8):
        a = (i / 8.0) * math.tau + 0.15
        r = 0.50 + (0.03 if i % 2 == 0 else -0.02)
        add_ico_clay(
            f"FireStone_{i}",
            0.14 if i % 2 == 0 else 0.115,
            (math.cos(a) * r, math.sin(a) * r, 0.09),
            m_stone1 if i % 2 == 0 else m_stone2,
            scale=(1.15, 0.95, 0.72),
            rot=(0, 0, math.degrees(a)),
            subdiv=1,
            wobble=0.012,
            seed=40 + i,
        )

    add_uv_sphere("Emissive_Embers", 0.35, (0, 0, 0.06), m_ember, scale=(1.0, 1.0, 0.26), segs=12, rings=6)

    for i in range(4):
        a = i * 45.0 + 18.0
        add_beveled_cyl(
            f"Log_{i}",
            0.078,
            0.072,
            0.68,
            (math.cos(math.radians(a)) * 0.05, math.sin(math.radians(a)) * 0.05, 0.16),
            m_log,
            verts=8,
            bevel_w=0.018,
            bevel_segs=1,
            rot=(74, 0, a),
        )

    flame_outer_prof = [(0.09, 0.17), (0.26, 0.27), (0.28, 0.43), (0.20, 0.63), (0.08, 0.83), (0.006, 0.94)]
    add_lathe("Emissive_FlameMain", flame_outer_prof, (0, 0, 0), m_flame_out, segs=10)
    flame_side_prof = [(0.05, 0.19), (0.15, 0.29), (0.14, 0.45), (0.06, 0.61), (0.005, 0.69)]
    add_lathe("Emissive_FlameSideL", flame_side_prof, (-0.14, -0.07, -0.02), m_flame_out, segs=8)
    add_lathe("Emissive_FlameSideR", flame_side_prof, (0.13, 0.08, -0.04), m_flame_out, segs=8)
    flame_inner_prof = [(0.05, 0.19), (0.17, 0.29), (0.16, 0.44), (0.07, 0.60), (0.005, 0.67)]
    add_lathe("Emissive_FlameCore", flame_inner_prof, (0, 0, 0.02), m_flame_in, segs=9)

    normalize_and_export("campfire.glb", ground_to_zero=True, max_radius=0.78, icon_name="icon_campfire.png", icon_cam_dist=1.80, icon_pitch=24.0)


# ============================================================
# 7. lantern (石灯笼 — 沉稳古石庭院灯笼，直落草地)
# ============================================================
def build_lantern():
    clear_scene()
    m_stone_l = make_mat("LanternStoneL", "#9C968C", roughness=0.82)
    m_stone_m = make_mat("LanternStoneM", "#807A71", roughness=0.84)
    m_moss = make_mat("LanternMoss", "#60914B", roughness=0.88)
    m_glow = make_mat("LanternGlow", "#FFE074", roughness=0.22, emission_hex="#FFD452", emission_strength=1.4)

    add_beveled_cyl("LanternBase", 0.46, 0.35, 0.18, (0, 0, 0.09), m_stone_l, verts=6, bevel_w=0.035, bevel_segs=2)
    add_beveled_cyl("LanternPost", 0.17, 0.14, 0.44, (0, 0, 0.37), m_stone_m, verts=8, bevel_w=0.025, bevel_segs=1)
    add_beveled_cyl("LanternPlatform", 0.26, 0.38, 0.12, (0, 0, 0.63), m_stone_l, verts=6, bevel_w=0.03, bevel_segs=2)
    add_beveled_cyl("Emissive_LanternCore", 0.19, 0.19, 0.28, (0, 0, 0.82), m_glow, verts=8, bevel_w=0.025, bevel_segs=1)
    for i in range(4):
        a = math.radians(45 + i * 90)
        add_beveled_cyl(
            f"LanternPillar_{i}",
            0.04,
            0.04,
            0.29,
            (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.82),
            m_stone_m,
            verts=6,
            bevel_w=0.008,
            bevel_segs=1,
        )
    roof_prof = [(0.52, 0.95), (0.54, 1.00), (0.41, 1.08), (0.22, 1.19), (0.10, 1.25)]
    add_lathe("LanternCap", roof_prof, (0, 0, 0), m_stone_m, segs=6)
    add_uv_sphere("LanternFinial", 0.095, (0, 0, 1.31), m_stone_l, scale=(1.0, 1.0, 1.15), segs=10, rings=6)
    add_uv_sphere("LanternMoss1", 0.09, (0.24, -0.14, 1.09), m_moss, scale=(1.2, 0.9, 0.45), segs=8, rings=5)

    normalize_and_export("lantern.glb", ground_to_zero=True, max_radius=0.72, icon_name="icon_lantern.png", icon_cam_dist=1.80, icon_pitch=20.0)


# ============================================================
# 8. lush_grass (野花草地 — 替换 TileTopCap：饱满翠绿草甸砖 + 繁茂白黄雏菊)
# ============================================================
def build_lush_grass():
    clear_scene()
    m_base = make_mat("MeadowBase", "#629642", roughness=0.82)
    m_tuft = make_mat("MeadowTuft", "#7AB051", roughness=0.80)
    m_petal_w = make_mat("DaisyWhite", "#FFFDF4", roughness=0.68)
    m_petal_y = make_mat("DaisyYellow", "#FFD94A", roughness=0.68)
    m_center = make_mat("DaisyCenter", "#EB8A38", roughness=0.68)

    # Replaces TileTopCap cleanly (z: -0.12 .. +0.025)
    add_hex_prism("MeadowHexCap", r_bot=0.955, r_top=0.96, height=0.145, z_center=-0.0475, mat=m_base, bevel_w=0.048, bevel_segs=2)

    tufts = [
        (-0.32, -0.18, 0.05, 0.24),
        (0.32, 0.20, 0.05, 0.23),
        (-0.10, 0.40, 0.04, 0.20),
        (0.30, -0.34, 0.04, 0.19),
        (-0.42, 0.22, 0.03, 0.18),
    ]
    for idx, (tx, ty, tz, tr) in enumerate(tufts):
        add_ico_clay(f"GrassTuft_{idx}", tr, (tx, ty, tz), m_tuft, scale=(1.18, 1.05, 0.56), subdiv=1, wobble=0.016, seed=50 + idx)

    flowers = [
        (-0.28, -0.14, 0.16, m_petal_y),
        (0.30, 0.18, 0.15, m_petal_w),
        (-0.08, 0.36, 0.14, m_petal_y),
        (0.26, -0.30, 0.13, m_petal_w),
        (-0.40, 0.20, 0.12, m_petal_w),
        (0.06, -0.08, 0.09, m_petal_y),
        (-0.04, -0.44, 0.10, m_petal_w),
    ]
    for f_idx, (fx, fy, fz, pmat) in enumerate(flowers):
        add_uv_sphere(f"FlwCenter_{f_idx}", 0.046, (fx, fy, fz + 0.014), m_center, segs=7, rings=4)
        for p in range(5):
            a = (p / 5.0) * math.tau + f_idx * 0.45
            add_uv_sphere(
                f"FlwPetal_{f_idx}_{p}",
                0.042,
                (fx + math.cos(a) * 0.062, fy + math.sin(a) * 0.062, fz),
                pmat,
                scale=(1.15, 1.15, 0.48),
                segs=6,
                rings=4,
            )

    normalize_and_export("lush_grass.glb", ground_to_zero=False, max_radius=0.965, ao_ground_z=-0.12)


# ============================================================
# 9. glow_mushroom (荧光苔藓菇 — 深湿润苔石 + 4 株高饱和幽蓝发光伞菇，直落草地)
# ============================================================
def build_glow_mushroom():
    clear_scene()
    m_rock = make_mat("MushRock", "#586063", roughness=0.78)
    m_moss = make_mat("MushMoss", "#4E8248", roughness=0.84)
    m_stem = make_mat("MushStem", "#CBEBE8", roughness=0.68)
    m_cap = make_mat("MushBlueCap", "#2FD1FF", roughness=0.24, emission_hex="#24CEFF", emission_strength=1.55)
    m_spot = make_mat("MushSpot", "#E8FDFF", roughness=0.18, emission_hex="#DFFBFF", emission_strength=1.9)

    add_ico_clay("MushRockMain", 0.44, (-0.12, 0.14, 0.24), m_rock, scale=(1.18, 0.98, 0.72), subdiv=2, wobble=0.025, seed=61)
    add_ico_clay("MushRockSide", 0.28, (0.34, -0.18, 0.15), m_rock, scale=(1.12, 0.95, 0.70), subdiv=1, wobble=0.015, seed=62)
    add_ico_clay("MushMossCap", 0.26, (-0.12, 0.12, 0.50), m_moss, scale=(1.15, 1.0, 0.34), subdiv=1, wobble=0.012, seed=63)

    mushrooms = [
        ("Big", (0.08, -0.06, 0.22), 0.36, 0.26, 0.065, (6, 8, 0)),
        ("Mid", (0.34, -0.24, 0.20), 0.25, 0.19, 0.048, (8, -12, 0)),
        ("Small1", (-0.34, -0.24, 0.10), 0.24, 0.17, 0.044, (-8, 12, 0)),
        ("Small2", (0.28, 0.24, 0.10), 0.20, 0.14, 0.036, (-6, -10, 0)),
    ]
    for tag, (mx, my, mz), stem_h, cap_r, stem_r, tilt in mushrooms:
        add_beveled_cyl(f"Stem_{tag}", stem_r * 1.25, stem_r * 0.85, stem_h, (mx, my, mz + stem_h * 0.45), m_stem, verts=9, bevel_w=0.012, bevel_segs=1, rot=tilt)
        cap_z = mz + stem_h * 0.82
        cap_prof = [
            (stem_r * 0.9, cap_z),
            (cap_r * 0.96, cap_z - 0.02),
            (cap_r * 1.05, cap_z + 0.05),
            (cap_r * 0.86, cap_z + cap_r * 0.54),
            (cap_r * 0.45, cap_z + cap_r * 0.80),
            (0.01, cap_z + cap_r * 0.87),
        ]
        add_lathe(f"Emissive_Cap_{tag}", cap_prof, (mx, my, 0), m_cap, segs=12)
        for s_i in range(4):
            a = s_i * (math.tau / 4.0) + 0.3
            add_uv_sphere(
                f"Emissive_Spot_{tag}_{s_i}",
                cap_r * 0.15,
                (mx + math.cos(a) * cap_r * 0.55, my + math.sin(a) * cap_r * 0.55, cap_z + cap_r * 0.52),
                m_spot,
                scale=(1.0, 1.0, 0.55),
                segs=7,
                rings=4,
            )

    normalize_and_export("glow_mushroom.glb", ground_to_zero=True, max_radius=0.82)


# ============================================================
# 10. frog (荷叶小青蛙 — overlay floating on recessed water z = -0.01)
# ============================================================
def build_frog():
    clear_scene()
    m_pad = make_mat("LilyPad", "#4F9140", roughness=0.76)
    m_body = make_mat("FrogGreen", "#78BF4C", roughness=0.66)
    m_belly = make_mat("FrogBelly", "#DDEAB0", roughness=0.74)
    m_cheek = make_mat("FrogCheek", "#F29494", roughness=0.74)
    m_white = make_mat("FrogEyeWhite", "#FFFFFF", roughness=0.16)
    m_pupil = make_mat("FrogPupil", "#201E1C", roughness=0.10)

    cx, cy, cz = 0.08, -0.10, -0.010
    bm = bmesh.new()
    segs = 14
    r = 0.34
    center_top = bm.verts.new((cx, cy, cz + 0.026))
    center_bot = bm.verts.new((cx, cy, cz))
    ring_top, ring_bot = [], []
    for i in range(segs):
        a = math.radians(24) + (i / (segs - 1)) * math.radians(312)
        ring_top.append(bm.verts.new((cx + math.cos(a) * r, cy + math.sin(a) * r, cz + 0.028)))
        ring_bot.append(bm.verts.new((cx + math.cos(a) * r * 0.96, cy + math.sin(a) * r * 0.96, cz)))
    for i in range(segs - 1):
        bm.faces.new((center_top, ring_top[i], ring_top[i + 1]))
        bm.faces.new((center_bot, ring_bot[i + 1], ring_bot[i]))
        bm.faces.new((ring_bot[i], ring_bot[i + 1], ring_top[i + 1], ring_top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    pm = bpy.data.meshes.new("LilyPad")
    bm.to_mesh(pm)
    bm.free()
    po = bpy.data.objects.new("LilyPad", pm)
    bpy.context.collection.objects.link(po)
    po.data.materials.append(m_pad)
    set_smooth(po)

    add_uv_sphere("FrogBody", 0.165, (cx, cy, cz + 0.135), m_body, scale=(1.15, 1.05, 0.84), segs=12, rings=8)
    add_uv_sphere("FrogBelly", 0.13, (cx, cy - 0.065, cz + 0.11), m_belly, scale=(0.92, 0.72, 0.68), segs=10, rings=6)
    add_uv_sphere("FrogLegL", 0.08, (cx - 0.135, cy + 0.035, cz + 0.08), m_body, scale=(0.8, 1.15, 0.75), segs=9, rings=6)
    add_uv_sphere("FrogLegR", 0.08, (cx + 0.135, cy + 0.035, cz + 0.08), m_body, scale=(0.8, 1.15, 0.75), segs=9, rings=6)
    for sx, side in ((-0.082, "L"), (0.082, "R")):
        add_uv_sphere(f"FrogEyeLid_{side}", 0.066, (cx + sx, cy - 0.065, cz + 0.245), m_body, segs=10, rings=6)
        add_uv_sphere(f"FrogEyeW_{side}", 0.052, (cx + sx, cy - 0.096, cz + 0.252), m_white, segs=9, rings=5)
        add_uv_sphere(f"FrogPupil_{side}", 0.028, (cx + sx, cy - 0.132, cz + 0.255), m_pupil, segs=8, rings=5)
        add_uv_sphere(f"FrogCheek_{side}", 0.032, (cx + sx * 1.45, cy - 0.11, cz + 0.155), m_cheek, scale=(1.1, 0.6, 0.75), segs=7, rings=4)

    normalize_and_export("frog.glb", ground_to_zero=False, max_radius=0.80, ao_ground_z=cz)


# ============================================================
# 11. firefly (林间萤火虫 — overlay)
# ============================================================
def build_firefly():
    clear_scene()
    m_glow = make_mat("FireflyGlow", "#FFE869", roughness=0.16, emission_hex="#FFE866", emission_strength=1.8)
    m_head = make_mat("FireflyHead", "#5B4A3C", roughness=0.75)
    m_wing = make_mat("FireflyWing", "#FFFDF2", roughness=0.30, alpha=0.78)

    spots = [
        (-0.28, -0.20, 0.64, 20),
        (0.30, 0.18, 0.84, -40),
        (0.05, -0.30, 1.05, 65),
        (-0.22, 0.26, 0.76, 130),
        (0.22, -0.08, 0.56, -110),
    ]
    for i, (fx, fy, fz, yaw) in enumerate(spots):
        add_uv_sphere(f"Emissive_Firefly_{i}", 0.052, (fx, fy, fz), m_glow, scale=(0.95, 1.28, 0.92), rot=(0, 0, yaw), segs=8, rings=5)
        a = math.radians(yaw)
        add_uv_sphere(f"FFHead_{i}", 0.024, (fx - math.sin(a) * 0.06, fy + math.cos(a) * 0.06, fz + 0.012), m_head, segs=6, rings=4)
        add_uv_sphere(f"FFWingL_{i}", 0.042, (fx - 0.036, fy, fz + 0.036), m_wing, scale=(1.2, 0.65, 0.2), rot=(15, -25, yaw), segs=6, rings=4)
        add_uv_sphere(f"FFWingR_{i}", 0.042, (fx + 0.036, fy, fz + 0.036), m_wing, scale=(1.2, 0.65, 0.2), rot=(15, 25, yaw), segs=6, rings=4)

    normalize_and_export("firefly.glb", ground_to_zero=False, max_radius=0.80, ao_ground_z=None)


# ============================================================
# 12. cat (打盹小橘猫 — overlay curled up in front of cabin)
# ============================================================
def build_cat():
    clear_scene()
    m_orange = make_mat("CatOrange", "#F29849", roughness=0.76)
    m_stripe = make_mat("CatStripe", "#D4702C", roughness=0.80)
    m_cream = make_mat("CatCream", "#FDECD2", roughness=0.78)
    m_pink = make_mat("CatPink", "#F2A0A0", roughness=0.76)
    m_dark = make_mat("CatEye", "#3A2D24", roughness=0.45)

    cx, cy, cz = 0.08, -0.56, 0.005
    add_uv_sphere("CatBody", 0.185, (cx, cy, cz + 0.13), m_orange, scale=(1.24, 0.94, 0.72), segs=12, rings=8)
    add_uv_sphere("CatStripe1", 0.082, (cx - 0.05, cy + 0.02, cz + 0.235), m_stripe, scale=(0.45, 1.15, 0.35), segs=8, rings=5)
    add_uv_sphere("CatStripe2", 0.075, (cx - 0.13, cy + 0.01, cz + 0.22), m_stripe, scale=(0.42, 1.05, 0.32), segs=8, rings=5)
    hx, hy, hz = cx + 0.165, cy - 0.045, cz + 0.155
    add_uv_sphere("CatHead", 0.125, (hx, hy, hz), m_orange, scale=(1.04, 1.0, 0.94), segs=12, rings=8)
    add_uv_sphere("CatMuzzle", 0.06, (hx + 0.02, hy - 0.09, hz - 0.02), m_cream, scale=(1.2, 0.75, 0.72), segs=8, rings=5)
    add_uv_sphere("CatNose", 0.018, (hx + 0.02, hy - 0.13, hz - 0.006), m_pink, segs=6, rings=4)
    add_beveled_cyl("CatEarL", 0.052, 0.012, 0.088, (hx - 0.065, hy + 0.01, hz + 0.112), m_orange, verts=4, bevel_w=0.012, bevel_segs=1, rot=(0, -18, 20))
    add_beveled_cyl("CatEarR", 0.052, 0.012, 0.088, (hx + 0.075, hy + 0.01, hz + 0.112), m_orange, verts=4, bevel_w=0.012, bevel_segs=1, rot=(0, 18, -20))
    add_beveled_box("CatEyeL", (0.042, 0.014, 0.012), (hx - 0.038, hy - 0.116, hz + 0.02), m_dark, bevel_w=0.003, bevel_segs=1)
    add_beveled_box("CatEyeR", (0.042, 0.014, 0.012), (hx + 0.060, hy - 0.112, hz + 0.02), m_dark, bevel_w=0.003, bevel_segs=1)
    add_uv_sphere("CatPawL", 0.050, (hx - 0.036, hy - 0.105, cz + 0.045), m_cream, scale=(1.1, 1.2, 0.65), segs=8, rings=5)
    add_uv_sphere("CatPawR", 0.050, (hx + 0.070, hy - 0.095, cz + 0.045), m_cream, scale=(1.1, 1.2, 0.65), segs=8, rings=5)
    add_torus("CatTail", 0.17, 0.042, (cx - 0.06, cy - 0.035, cz + 0.065), m_stripe, maj_segs=14, min_segs=6, scale=(1.15, 0.92, 0.85))

    normalize_and_export("cat.glb", ground_to_zero=False, max_radius=0.86, ao_ground_z=cz)


# ============================================================
# 13. bird_nest (树梢鸟窝 — overlay perched on pine)
# ============================================================
def build_bird_nest():
    clear_scene()
    m_twig = make_mat("NestTwig", "#C99850", roughness=0.90)
    m_twig_d = make_mat("NestDark", "#9C7036", roughness=0.92)
    m_egg = make_mat("NestEgg", "#B8EAD4", roughness=0.50)
    m_bird = make_mat("BirdBody", "#F8D45F", roughness=0.74)
    m_beak = make_mat("BirdBeak", "#EB8142", roughness=0.66)
    m_eye = make_mat("BirdEye", "#26201C", roughness=0.18)

    nx, ny, nz = 0.24, -0.20, 0.94
    add_beveled_cyl("NestCup", 0.14, 0.19, 0.11, (nx, ny, nz), m_twig, verts=12, bevel_w=0.025, bevel_segs=1)
    add_torus("NestRim", 0.175, 0.044, (nx, ny, nz + 0.058), m_twig_d, maj_segs=14, min_segs=6)
    add_uv_sphere("Egg1", 0.048, (nx - 0.048, ny + 0.02, nz + 0.068), m_egg, scale=(0.88, 0.88, 1.18), rot=(12, -15, 0), segs=9, rings=6)
    add_uv_sphere("Egg2", 0.047, (nx + 0.048, ny + 0.015, nz + 0.068), m_egg, scale=(0.88, 0.88, 1.18), rot=(-10, 18, 0), segs=9, rings=6)
    add_uv_sphere("Egg3", 0.046, (nx, ny - 0.048, nz + 0.066), m_egg, scale=(0.88, 0.88, 1.18), rot=(18, 5, 0), segs=9, rings=6)

    bx, by, bz = nx + 0.125, ny - 0.085, nz + 0.135
    add_uv_sphere("BirdBody", 0.078, (bx, by, bz), m_bird, scale=(0.95, 1.18, 0.92), segs=10, rings=6)
    add_uv_sphere("BirdHead", 0.056, (bx, by - 0.058, bz + 0.062), m_bird, segs=9, rings=6)
    add_beveled_cyl("BirdBeak", 0.024, 0.004, 0.048, (bx, by - 0.12, bz + 0.056), m_beak, verts=6, bevel_w=0.003, bevel_segs=1, rot=(-90, 0, 0))
    add_uv_sphere("BirdEyeL", 0.013, (bx - 0.038, by - 0.092, bz + 0.072), m_eye, segs=6, rings=4)
    add_uv_sphere("BirdEyeR", 0.013, (bx + 0.038, by - 0.092, bz + 0.072), m_eye, segs=6, rings=4)

    normalize_and_export("bird_nest.glb", ground_to_zero=False, max_radius=0.80, ao_ground_z=None)


# ============================================================
# 14. steam (暖意温泉雾 — overlay on water)
# ============================================================
def build_steam():
    clear_scene()
    m_steam = make_mat("HotSpringSteam", "#FFFFFF", roughness=0.92, alpha=0.56)

    puffs = [
        (-0.15, -0.07, 0.30, 0.16, (1.15, 1.0, 0.82)),
        (0.15, 0.09, 0.45, 0.145, (1.05, 1.1, 0.85)),
        (-0.08, 0.07, 0.60, 0.13, (1.1, 0.95, 0.88)),
        (0.09, -0.08, 0.74, 0.11, (1.0, 1.0, 0.90)),
        (-0.02, 0.02, 0.88, 0.085, (1.05, 0.95, 0.92)),
    ]
    for i, (px, py, pz, pr, sc) in enumerate(puffs):
        add_ico_clay(f"SteamPuff_{i}", pr, (px, py, pz), m_steam, scale=sc, subdiv=2, wobble=0.016, seed=80 + i)

    normalize_and_export("steam.glb", ground_to_zero=False, max_radius=0.75, ao_ground_z=None)


# ============================================================
# 15. Cute 3D Clay Eraser Icon for Clear Tool
# ============================================================
def render_clear_icon():
    clear_scene()
    m_pink = make_mat("EraserPink", "#F2A29B", roughness=0.74)
    m_sleeve = make_mat("EraserSleeve", "#F7EEDC", roughness=0.78)
    m_band = make_mat("EraserBand", "#E2B574", roughness=0.65)
    add_beveled_box("EraserBody", (0.72, 0.42, 0.28), (-0.08, 0, 0.20), m_pink, bevel_w=0.06, bevel_segs=2, rot=(14, -18, 22))
    add_beveled_box("EraserPaper", (0.46, 0.45, 0.31), (0.14, 0.02, 0.26), m_sleeve, bevel_w=0.04, bevel_segs=2, rot=(14, -18, 22))
    add_beveled_box("EraserStripe", (0.10, 0.46, 0.32), (-0.04, -0.01, 0.22), m_band, bevel_w=0.02, bevel_segs=1, rot=(14, -18, 22))
    render_item_icon("icon_clear.png", cam_dist=1.85, yaw_deg=26.0, pitch_deg=24.0)


def main():
    print("=== Building Pocket Terrarium Reference-Quality Clay GLBs + 3D Icons ===")
    build_hex_tile()
    build_soil()
    build_water()
    build_rock()
    build_pine()
    build_cabin()
    build_campfire()
    build_lantern()
    build_lush_grass()
    build_glow_mushroom()
    build_frog()
    build_firefly()
    build_cat()
    build_bird_nest()
    build_steam()
    render_clear_icon()
    print("=== All 15 GLBs & 8 studio 3D icons completed! ===")


if __name__ == "__main__":
    main()

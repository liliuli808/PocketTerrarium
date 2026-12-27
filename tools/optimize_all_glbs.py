"""
Pocket Terrarium — In-Place Live-Scene Draw-Call & Triangle Consolidator (Blender 4.2 MCP)
Called directly on freshly built Blender scenes (BEFORE glTF export) so:
  - Every opaque matte clay object has exact Principled BSDF Base Color × Vertex AO baked into
    a SINGLE CORNER BYTE_COLOR attribute ('Col'), then joined into 1 mesh ('ClayBody') with 1 material!
  - Glossy/metallic opaque objects merge into 1 mesh ('GlossyBody') with 1 material.
  - Translucent parts merge into 1 mesh ('TransparentBody').
  - Emissive parts merge into 1 mesh ('Emissive_Parts', or Emissive_FlameA/B for campfire).
  - ShaderNodeVertexColor('Col') is linked to Principled BSDF Base Color so Blender 4.2 glTF
    exporter ALWAYS writes COLOR_0 cleanly with zero warnings and 100% exact colors!
"""

import os
import sys
import bpy

sys.path.insert(0, "/home/jichi/PocketTerrarium/tools")
import blender_master_craft as mc

TRI_BUDGETS = {
    "underground_cutaway.glb": 2400,
    "sakura_tree.glb": 1450,
    "spirit_treehouse.glb": 1450,
    "cabin.glb": 1450,
    "pine.glb": 1400,
    "capybara.glb": 1400,
    "forest_lake.glb": 1400,
    "cat.glb": 1400,
    "frog.glb": 1400,
    "milk_frog.glb": 1400,
    "milk_frog_laugh.glb": 1400,
    "milk_frog_laugh_belly.glb": 1400,
    "mole.glb": 1400,
    "star_owl.glb": 1400,
    "campfire.glb": 1400,
    "floating_cloud.glb": 1350,
    "mini_balloon.glb": 1400,
    "sky_island.glb": 1350,
    "underground_spring.glb": 1400,
    "glow_crystal.glb": 1200,
    "root_burrow.glb": 1350,
    "flower_red.glb": 1200,
    "flower_pink.glb": 1200,
    "flower_white.glb": 1200,
    "star_rose.glb": 1400,
    "clover.glb": 1350,
    "daisy.glb": 1400,
    "willow.glb": 1450,
    "lavender.glb": 1400,
    "maple_tree.glb": 1450,
    "lily_bell.glb": 1400,
    "golden_ginkgo.glb": 1450,
    "stone_path.glb": 1350,
    "wood_fence.glb": 1350,
    "watermill.glb": 1450,
    "onsen_pool.glb": 1400,
    "forest_mailbox.glb": 1400,
    "snail.glb": 1400,
    "ladybug.glb": 1350,
    "sparrow.glb": 1400,
    "squirrel.glb": 1400,
    "blue_butterfly.glb": 1400,
    "hedgehog.glb": 1400,
    "aurora_deer.glb": 1450,
    "growth_potion.glb": 1400,
}
DEFAULT_BUDGET = 1400


def _get_mat_props(mat):
    bc = (0.8, 0.8, 0.8, 1.0)
    rough = 0.78
    metal = 0.0
    alpha = 1.0
    em_col = (0.0, 0.0, 0.0, 1.0)
    em_str = 0.0
    if mat and mat.use_nodes and mat.node_tree:
        for n in mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                bc = tuple(n.inputs["Base Color"].default_value)
                rough = float(n.inputs["Roughness"].default_value)
                metal = float(n.inputs["Metallic"].default_value)
                alpha = float(n.inputs["Alpha"].default_value)
                if "Emission Color" in n.inputs:
                    em_col = tuple(n.inputs["Emission Color"].default_value)
                if "Emission Strength" in n.inputs:
                    em_str = float(n.inputs["Emission Strength"].default_value)
                break
    is_transparent = (alpha < 0.98) or (mat is not None and mat.blend_method == "BLEND")
    em_lum = 0.2126 * em_col[0] + 0.7152 * em_col[1] + 0.0722 * em_col[2]
    is_emissive = (em_str > 0.05 and em_lum > 0.03)
    return {
        "bc": bc,
        "rough": rough,
        "metal": metal,
        "alpha": alpha,
        "em_col": em_col,
        "em_str": em_str,
        "is_transparent": is_transparent,
        "is_emissive": is_emissive,
    }


def _make_vcol_mat(name: str, roughness: float = 0.78, metallic: float = 0.0, coat: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    vcol_node = nt.nodes.new("ShaderNodeVertexColor")
    vcol_node.layer_name = "Col"
    nt.links.new(vcol_node.outputs["Color"], bsdf.inputs["Base Color"])
    if "Coat Weight" in bsdf.inputs and coat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    return mat


def _bake_single_vcol(obj):
    """Bake polygon material Base Color × existing 'Col' AO into ONE clean CORNER BYTE_COLOR 'Col'."""
    mesh = obj.data
    if not mesh.vertices or not mesh.polygons:
        return

    # Read existing AO from 'Col' if present
    existing_ao = None
    old_attr = mesh.color_attributes.get("Col")
    if old_attr is not None and len(old_attr.data) == len(mesh.loops) and old_attr.domain == "CORNER":
        existing_ao = [tuple(c.color) for c in old_attr.data]

    # Remove ALL existing color attributes so ONLY our clean single 'Col' exists!
    for attr in list(mesh.color_attributes):
        mesh.color_attributes.remove(attr)

    col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = col_attr
    mesh.color_attributes.render_color_index = 0

    mat_bcs = [_get_mat_props(m)["bc"] for m in mesh.materials] or [(0.8, 0.8, 0.8, 1.0)]

    for poly in mesh.polygons:
        mi = poly.material_index if poly.material_index < len(mat_bcs) else 0
        mr, mg, mb, _ = mat_bcs[mi]
        for li in poly.loop_indices:
            if existing_ao is not None:
                ar, ag, ab, _ = existing_ao[li]
            else:
                ar, ag, ab = 1.0, 1.0, 1.0
            col_attr.data[li].color = (
                min(1.0, mr * ar),
                min(1.0, mg * ag),
                min(1.0, mb * ab),
                1.0,
            )
    mesh.update()


def _join_bucket(objs, target_name: str, override_mat=None):
    if not objs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.select_set(False)

    if len(objs) == 1:
        merged = objs[0]
        merged.name = target_name
    else:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        merged = bpy.context.active_object
        merged.name = target_name

    if override_mat is not None:
        merged.data.materials.clear()
        merged.data.materials.append(override_mat)
        # Ensure single active 'Col' attribute index 0
        if "Col" in merged.data.color_attributes:
            merged.data.color_attributes.active_color = merged.data.color_attributes["Col"]
            merged.data.color_attributes.render_color_index = 0
    return merged


def consolidate_live_scene(filename: str):
    """Decimate over-budget geometry + bake BaseColor*AO into single 'Col' + join into 1–3 meshes."""
    if filename == "hex_tile.glb":
        return {"file": filename, "skipped": True}

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.polygons) > 0]
    if not meshes:
        return {"file": filename, "error": "no meshes"}

    before_meshes = len(meshes)
    before_tris = mc.count_scene_tris()

    for o in meshes:
        if o.data.users > 1:
            o.data = o.data.copy()

    # Smart silhouette-preserving decimation BEFORE baking & joining
    budget = TRI_BUDGETS.get(filename, DEFAULT_BUDGET)
    if before_tris > budget:
        ratio = max(0.24, (budget * 0.94) / float(before_tris))
        for o in meshes:
            if len(o.data.polygons) < 32:
                continue
            mod = o.modifiers.new("Decimate", "DECIMATE")
            mod.ratio = ratio
            mc.apply_modifiers(o)

    clay_matte = []
    glossy_opaque = []
    transparent = []
    emissive_groups = {}

    for o in meshes:
        mat0 = o.data.materials[0] if o.data.materials else None
        props = _get_mat_props(mat0)
        is_em = o.name.startswith("Emissive_") or props["is_emissive"]

        if is_em:
            if filename == "campfire.glb" and "Flame" in o.name:
                gname = "Emissive_FlameA" if ("Core" in o.name or "MidA" in o.name or "OutA" in o.name) else "Emissive_FlameB"
            else:
                gname = "Emissive_Parts"
            emissive_groups.setdefault(gname, []).append(o)
        elif props["is_transparent"]:
            # Strip unused color attrs on transparent meshes so glTF exports clean transparent base color
            for attr in list(o.data.color_attributes):
                o.data.color_attributes.remove(attr)
            transparent.append(o)
        elif props["rough"] < 0.36 or props["metal"] > 0.25:
            _bake_single_vcol(o)
            glossy_opaque.append(o)
        else:
            _bake_single_vcol(o)
            clay_matte.append(o)

    if clay_matte:
        m_clay = _make_vcol_mat("SharedClayMat", roughness=0.78, metallic=0.0, coat=0.0)
        _join_bucket(clay_matte, "ClayBody", override_mat=m_clay)

    if glossy_opaque:
        m_gloss = _make_vcol_mat("SharedGlossyMat", roughness=0.22, metallic=0.10, coat=0.45)
        _join_bucket(glossy_opaque, "GlossyBody", override_mat=m_gloss)

    if transparent:
        _join_bucket(transparent, "TransparentBody", override_mat=None)

    for gname, gobjs in emissive_groups.items():
        for go in gobjs:
            for attr in list(go.data.color_attributes):
                go.data.color_attributes.remove(attr)
        _join_bucket(gobjs, gname, override_mat=None)

    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)

    bpy.context.view_layer.update()
    after_meshes = len([o for o in bpy.context.scene.objects if o.type == "MESH"])
    after_tris = mc.count_scene_tris()
    return {
        "file": filename,
        "meshes": f"{before_meshes}->{after_meshes}",
        "tris": f"{before_tris}->{after_tris}",
    }

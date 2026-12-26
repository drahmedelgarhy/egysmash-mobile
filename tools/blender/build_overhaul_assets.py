"""Build EGYSMASH overhaul 3D assets in headless Blender 4.0.2.

Exports three sunlit cartoon-3D Egyptian-fantasy PBR GLB assets (< 4,500 tris each,
embedded Principled BSDF materials, zero external texture dependencies):
  1. assets/arcade/arcade_cannon.glb
  2. assets/arcade/prop_tnt_barrel.glb
  3. assets/arcade/prop_gold_relic.glb

Coordinate conventions (Blender Z-up -> glTF Y-up via export_yup=True):
  - Blender (x, y, z) exports to glTF (x, z, -y).
  - For arcade_cannon.glb, Godot rotates the imported root 180 deg on Y:
      * Blender -Y  -> glTF +Z -> Godot -Z (downrange barrel direction).
      * Cannon_Pitch sits at Blender (0, 0, 0.65) -> Godot PITCH_LOCAL_Y = 0.65.
      * Muzzle lip tip sits at Blender y = -1.48 -> Godot MUZZLE_LOCAL_LEN = 1.48.
  - Material names on the cannon intentionally preserve Godot's
    _apply_cannon_materials() substring hooks ("Gold", "Red", "Blue", "Bore"),
    while "Wood", "Bronze", and "Brass" retain their embedded GLB PBR values.

Usage:
  /usr/bin/blender --background --python tools/blender/build_overhaul_assets.py
"""

from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


# ==============================================================================
# Paths & Constants
# ==============================================================================

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "arcade")

CANNON_PITCH_Z = 0.65     # Matches smash_arena.gd PITCH_LOCAL_Y := 0.65
CANNON_MUZZLE_Y = -1.48   # Matches smash_arena.gd MUZZLE_LOCAL_LEN := 1.48


# ==============================================================================
# Scene, Material & Mesh Utilities (Blender 4.0.2 Safe)
# ==============================================================================

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def make_pbr_mat(
    name: str,
    base_color: tuple[float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.4,
    specular: float = 0.5,
    coat: float = 0.0,
    coat_roughness: float = 0.12,
    emission: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    """Create a Blender 4.0.2 Principled BSDF material with glTF-safe sockets."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    # Viewport diffuse color helps Workbench sanity renders
    mat.diffuse_color = (*base_color, 1.0)
    mat.metallic = metallic
    mat.roughness = roughness
    return mat


def finalize_bmesh_object(
    name: str,
    bm: bmesh.types.BMesh,
    mat: bpy.types.Material,
    parent: bpy.types.Object | None = None,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth: bool = True,
    split_angle_deg: float | None = 42.0,
) -> bpy.types.Object:
    """Convert BMesh to mesh object with outward normals, bevel-friendly shading, and optional EdgeSplit."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = rotation
    obj.data.materials.append(mat)

    for poly in mesh.polygons:
        poly.use_smooth = smooth

    if smooth and split_angle_deg is not None:
        mod = obj.modifiers.new(name="EdgeSplit", type="EDGE_SPLIT")
        mod.use_edge_angle = True
        mod.split_angle = math.radians(split_angle_deg)
        mod.use_edge_sharp = True
        apply_modifiers(obj)

    if parent is not None:
        obj.parent = parent
    return obj


def apply_modifiers(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def add_empty(
    name: str,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "ARROWS"
    emp.empty_display_size = 0.25
    emp.location = location
    bpy.context.collection.objects.link(emp)
    if parent is not None:
        emp.parent = parent
    return emp


def bm_add_lathe_y(
    bm: bmesh.types.BMesh,
    profile_yr: list[tuple[float, float]],
    segments: int = 20,
    cap_start: bool = False,
    cap_end: bool = False,
) -> None:
    """Revolve a (y, radius) profile around the Y axis."""
    rings: list[list[bmesh.types.BMVert]] = []
    for y, r in profile_yr:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            ring.append(bm.verts.new((r * math.cos(ang), y, r * math.sin(ang))))
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_start and len(rings) > 0:
        bm.faces.new(list(reversed(rings[0])))
    if cap_end and len(rings) > 0:
        bm.faces.new(rings[-1])


def bm_add_lathe_z(
    bm: bmesh.types.BMesh,
    profile_zr: list[tuple[float, float]],
    segments: int = 16,
    cap_bottom: bool = False,
    cap_top: bool = False,
    phase: float = 0.0,
) -> None:
    """Revolve a (z, radius) profile around the Z axis."""
    rings: list[list[bmesh.types.BMVert]] = []
    for z, r in profile_zr:
        ring = []
        for i in range(segments):
            ang = phase + 2.0 * math.pi * i / segments
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_bottom and len(rings) > 0:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and len(rings) > 0:
        bm.faces.new(rings[-1])


def bm_add_ring_y(
    bm: bmesh.types.BMesh,
    y0: float,
    y1: float,
    r_inner: float,
    r_outer: float,
    bevel: float = 0.015,
    segments: int = 16,
) -> None:
    """Add a chamfered metallic hoop/collar revolved around Y (4-point crisp cartoon bevel)."""
    b = min(bevel, (y1 - y0) * 0.42, (r_outer - r_inner) * 0.42)
    profile = [
        (y0, r_inner),
        (y0 + b, r_outer),
        (y1 - b, r_outer),
        (y1, r_inner),
    ]
    bm_add_lathe_y(bm, profile, segments=segments)


def bm_add_ring_z(
    bm: bmesh.types.BMesh,
    z0: float,
    z1: float,
    r_inner: float,
    r_outer: float,
    bevel: float = 0.012,
    segments: int = 16,
    phase: float = 0.0,
) -> None:
    """Add a chamfered metallic hoop/collar revolved around Z (4-point crisp cartoon bevel)."""
    b = min(bevel, (z1 - z0) * 0.42, (r_outer - r_inner) * 0.42)
    profile = [
        (z0, r_inner),
        (z0 + b, r_outer),
        (z1 - b, r_outer),
        (z1, r_inner),
    ]
    bm_add_lathe_z(bm, profile, segments=segments, phase=phase)


def bm_add_beveled_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel_offset: float = 0.018,
    bevel_segments: int = 1,
) -> None:
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    bmesh.ops.scale(tmp, vec=Vector(size), verts=tmp.verts)
    if bevel_offset > 0.0:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=bevel_offset,
            segments=bevel_segments,
            affect="EDGES",
            clamp_overlap=True,
        )
    rot_m = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    trans_m = Matrix.Translation(Vector(center))
    bmesh.ops.transform(tmp, matrix=trans_m @ rot_m, verts=tmp.verts)
    _merge_bm(bm, tmp)


def bm_add_extruded_polygon_x(
    bm: bmesh.types.BMesh,
    pts_yz: list[tuple[float, float]],
    x_center: float,
    thickness: float,
    bevel_offset: float = 0.016,
) -> None:
    """Create a beveled plate from a 2D (y, z) polygon extruded along X."""
    tmp = bmesh.new()
    hx = thickness * 0.5
    v_pos = [tmp.verts.new((hx, y, z)) for y, z in pts_yz]
    v_neg = [tmp.verts.new((-hx, y, z)) for y, z in pts_yz]
    tmp.faces.new(v_pos)
    tmp.faces.new(list(reversed(v_neg)))
    n = len(pts_yz)
    for i in range(n):
        ni = (i + 1) % n
        tmp.faces.new((v_neg[i], v_neg[ni], v_pos[ni], v_pos[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    if bevel_offset > 0.0:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=bevel_offset,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    bmesh.ops.translate(tmp, vec=Vector((x_center, 0.0, 0.0)), verts=tmp.verts)
    _merge_bm(bm, tmp)


def bm_add_prism_along_axis(
    bm: bmesh.types.BMesh,
    p0: Vector,
    p1: Vector,
    r0: float,
    r1: float,
    segments: int = 8,
    cap_ends: bool = True,
) -> None:
    axis = p1 - p0
    length = axis.length
    if length < 1e-6:
        return
    tmp = bmesh.new()
    bmesh.ops.create_cone(
        tmp,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r0,
        radius2=r1,
        depth=length,
    )
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(axis.normalized())
    mat = Matrix.Translation((p0 + p1) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.transform(tmp, matrix=mat, verts=tmp.verts)
    _merge_bm(bm, tmp)


def bm_add_rivet(
    bm: bmesh.types.BMesh,
    pos: Vector,
    normal: Vector,
    radius: float = 0.022,
    height: float = 0.018,
    segments: int = 4,
) -> None:
    bm_add_prism_along_axis(
        bm,
        pos - normal * 0.004,
        pos + normal * height,
        radius,
        radius * 0.42,
        segments=segments,
        cap_ends=True,
    )


def bm_add_oct_prism_y(
    bm: bmesh.types.BMesh,
    y_center: float,
    thickness: float,
    radius: float,
    segments: int = 8,
    bevel_offset: float = 0.012,
    phase: float = math.pi / 8.0,
) -> None:
    tmp = bmesh.new()
    hy = thickness * 0.5
    v_f = []
    v_b = []
    for i in range(segments):
        ang = phase + 2.0 * math.pi * i / segments
        x = radius * math.cos(ang)
        z = radius * math.sin(ang)
        v_f.append(tmp.verts.new((x, -hy, z)))
        v_b.append(tmp.verts.new((x, hy, z)))
    tmp.faces.new(v_f)
    tmp.faces.new(list(reversed(v_b)))
    for i in range(segments):
        ni = (i + 1) % segments
        tmp.faces.new((v_b[i], v_b[ni], v_f[ni], v_f[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    if bevel_offset > 0.0:
        bmesh.ops.bevel(
            tmp,
            geom=list(tmp.edges),
            offset=bevel_offset,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    bmesh.ops.translate(tmp, vec=Vector((0.0, y_center, 0.0)), verts=tmp.verts)
    _merge_bm(bm, tmp)


def _merge_bm(dst: bmesh.types.BMesh, src: bmesh.types.BMesh) -> None:
    tmp_mesh = bpy.data.meshes.new("_tmp_merge")
    src.to_mesh(tmp_mesh)
    src.free()
    dst.from_mesh(tmp_mesh)
    bpy.data.meshes.remove(tmp_mesh)


def apply_static_prop_centering(
    objects: list[bpy.types.Object],
    target_height: float | None = None,
    target_xy_max: float | None = None,
) -> None:
    """Bake object transforms, center combined AABB at (0, 0, 0), and optionally normalize scale."""
    bpy.context.view_layer.update()
    all_pts = []
    for obj in objects:
        mw = obj.matrix_world
        for v in obj.data.vertices:
            all_pts.append(mw @ v.co)
    mn = Vector((min(p.x for p in all_pts), min(p.y for p in all_pts), min(p.z for p in all_pts)))
    mx = Vector((max(p.x for p in all_pts), max(p.y for p in all_pts), max(p.z for p in all_pts)))
    center = (mn + mx) * 0.5
    dims = mx - mn

    scale_factor = 1.0
    if target_height is not None and dims.z > 1e-5:
        scale_factor = target_height / dims.z
    elif target_xy_max is not None and max(dims.x, dims.y) > 1e-5:
        scale_factor = target_xy_max / max(dims.x, dims.y)

    for obj in objects:
        mw = obj.matrix_world.copy()
        for v in obj.data.vertices:
            p = (mw @ v.co) - center
            v.co = p * scale_factor
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        obj.data.update()


def count_tris_in_scene() -> int:
    total = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    return total


def export_glb(filepath: str) -> None:
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
    )
    tris = count_tris_in_scene()
    size_bytes = os.path.getsize(filepath)
    print(f"[EXPORT] {os.path.relpath(filepath, REPO_ROOT)}: {tris} tris, {size_bytes:,} bytes")


# ==============================================================================
# 1. Royal Egyptian Arcade Cannon (arcade_cannon.glb)
# ==============================================================================

def build_arcade_cannon() -> None:
    reset_scene()

    # Palette — preserves Godot _apply_cannon_materials hooks ("Red", "Blue", "Gold", "Bore")
    # while Wood, Bronze, and Brass keep their embedded PBR shaders directly in Godot.
    mat_red = make_pbr_mat(
        "ACan_Red", (0.76, 0.055, 0.085), metallic=0.14, roughness=0.22, coat=0.72, coat_roughness=0.10
    )
    mat_blue = make_pbr_mat(
        "ACan_Blue", (0.035, 0.28, 0.84), metallic=0.18, roughness=0.22, coat=0.68, coat_roughness=0.12
    )
    mat_gold = make_pbr_mat(
        "ACan_Gold", (0.96, 0.72, 0.14), metallic=0.88, roughness=0.20,
        emission=(0.90, 0.56, 0.08), emission_strength=0.07,
    )
    mat_bore = make_pbr_mat(
        "ACan_Bore", (0.025, 0.025, 0.05), metallic=0.0, roughness=0.96, specular=0.04
    )
    mat_wood = make_pbr_mat(
        "ACan_Wood", (0.21, 0.095, 0.042), metallic=0.0, roughness=0.58, specular=0.35
    )
    mat_bronze = make_pbr_mat(
        "ACan_Bronze", (0.22, 0.14, 0.075), metallic=0.82, roughness=0.34, specular=0.55
    )
    mat_brass = make_pbr_mat(
        "ACan_Brass", (0.74, 0.52, 0.17), metallic=0.85, roughness=0.26, specular=0.60
    )

    # Exact articulated node hierarchy expected by smash_arena.gd
    cannon_yaw = add_empty("Cannon_Yaw", (0.0, 0.0, 0.0))
    cannon_pitch = add_empty("Cannon_Pitch", (0.0, 0.0, CANNON_PITCH_Z), parent=cannon_yaw)
    cannon_barrel = add_empty("Cannon_Barrel", (0.0, 0.0, 0.0), parent=cannon_pitch)

    # --- CANNON_YAW: Stepped Octagonal Pedestal Turntable ---
    phase = math.pi / 8.0

    # Ground-seated dark-bronze plinth molding (z = 0.00 -> 0.076)
    bm_plinth = bmesh.new()
    bm_add_lathe_z(
        bm_plinth,
        [
            (0.000, 1.04),
            (0.000, 1.12),
            (0.036, 1.12),
            (0.056, 1.07),
            (0.076, 1.05),
            (0.076, 0.0),
        ],
        segments=8,
        cap_bottom=True,
        cap_top=False,
        phase=phase,
    )
    finalize_bmesh_object("Yaw_Plinth_Bronze", bm_plinth, mat_bronze, parent=cannon_yaw, split_angle_deg=35.0)

    # Stepped lapis-blue turntable drum (hollow center r=0.56 so barrel recoil never clips deck)
    bm_ped = bmesh.new()
    bm_add_lathe_z(
        bm_ped,
        [
            (0.072, 1.00),
            (0.118, 0.99),
            (0.140, 0.93),
            (0.140, 0.56),
            (0.076, 0.56),
        ],
        segments=8,
        cap_bottom=False,
        cap_top=False,
        phase=phase,
    )
    finalize_bmesh_object("Yaw_Pedestal_Blue", bm_ped, mat_blue, parent=cannon_yaw, split_angle_deg=35.0)

    # Embossed burnished-gold turntable collar ring + upper beveled lip
    bm_collar = bmesh.new()
    bm_add_ring_z(bm_collar, 0.125, 0.168, 0.80, 0.945, bevel=0.014, segments=8, phase=phase)
    # Lower subtle gold pinstripe ring between plinth and lapis drum
    bm_add_ring_z(bm_collar, 0.068, 0.088, 0.98, 1.045, bevel=0.007, segments=8, phase=phase)
    finalize_bmesh_object("Yaw_Collar_Gold", bm_collar, mat_gold, parent=cannon_yaw, split_angle_deg=35.0)

    # Recessed dark-bronze barbette rim framing the open cradle pit (r_inner=0.56 -> 0.80)
    bm_deck = bmesh.new()
    bm_add_ring_z(bm_deck, 0.128, 0.150, 0.56, 0.80, bevel=0.008, segments=12)
    finalize_bmesh_object("Yaw_Deck_Bronze", bm_deck, mat_bronze, parent=cannon_yaw, split_angle_deg=40.0)

    # 8 brass collar studs around the octagonal plinth faces
    bm_yaw_brass = bmesh.new()
    for i in range(8):
        ang = phase + (2.0 * math.pi * (i + 0.5)) / 8.0
        r_stud = 0.935
        nrm = Vector((math.cos(ang), math.sin(ang), 0.18)).normalized()
        pos = Vector((r_stud * math.cos(ang), r_stud * math.sin(ang), 0.105))
        bm_add_rivet(bm_yaw_brass, pos, nrm, radius=0.028, height=0.020, segments=4)

    # --- CANNON_YAW: Arched Dark-Cedar Carriage Cheeks & Cross-Beams ---
    bm_wood = bmesh.new()
    bm_strap = bmesh.new()

    cheek_profile = [
        (-0.52, 0.14),   # front lower foot (solidly on turntable deck)
        (-0.52, 0.36),   # front vertical cheek lip
        (-0.43, 0.48),   # front chamfer rising
        (-0.21, 0.67),   # forward trunnion arch shoulder
        (0.00, 0.70),    # trunnion saddle crest
        (0.20, 0.66),    # rear trunnion shoulder
        (0.35, 0.52),    # step 1 down
        (0.48, 0.50),    # step 1 flat
        (0.53, 0.39),    # step 2 down
        (0.66, 0.37),    # rear tail step (inside octagonal plinth apothem!)
        (0.68, 0.14),    # rear lower foot
    ]

    for side in (-1.0, 1.0):
        cx = side * 0.62
        bm_add_extruded_polygon_x(bm_wood, cheek_profile, x_center=cx, thickness=0.15, bevel_offset=0.016)

        # Curved dark-bronze side reinforcing strap band hugging cheek contour
        strap_segs = [
            (Vector((cx + side * 0.077, -0.45, 0.39)), Vector((cx + side * 0.077, -0.21, 0.61))),
            (Vector((cx + side * 0.077, 0.20, 0.60)), Vector((cx + side * 0.077, 0.45, 0.43))),
            (Vector((cx + side * 0.077, -0.48, 0.21)), Vector((cx + side * 0.077, 0.63, 0.21))),
        ]
        for p0, p1 in strap_segs:
            mid = (p0 + p1) * 0.5
            delta = p1 - p0
            pitch_x = math.atan2(delta.z, delta.y)
            bm_add_beveled_box(
                bm_strap,
                size=(0.026, delta.length + 0.04, 0.054),
                center=(mid.x, mid.y, mid.z),
                rot_euler=(pitch_x, 0.0, 0.0),
                bevel_offset=0.007,
            )

        # Cheek lower-strap brass rivets
        for ry in (-0.39, 0.0, 0.36, 0.55):
            bm_add_rivet(
                bm_yaw_brass,
                Vector((cx + side * 0.090, ry, 0.21)),
                Vector((side, 0.0, 0.0)),
                radius=0.022,
                height=0.016,
                segments=4,
            )

        # Brass trunnion bearing cap arching over (cx, 0.0, CANNON_PITCH_Z)
        tmp_cap = bmesh.new()
        for ang_idx in range(6):
            a0 = math.pi * ang_idx / 6.0
            a1 = math.pi * (ang_idx + 1) / 6.0
            r_in, r_out = 0.098, 0.155
            p_a = (r_in * math.cos(a0), CANNON_PITCH_Z + r_in * math.sin(a0))
            p_b = (r_out * math.cos(a0), CANNON_PITCH_Z + r_out * math.sin(a0))
            p_c = (r_out * math.cos(a1), CANNON_PITCH_Z + r_out * math.sin(a1))
            p_d = (r_in * math.cos(a1), CANNON_PITCH_Z + r_in * math.sin(a1))
            hx = 0.090
            vs_n = [tmp_cap.verts.new((cx - hx, y, z)) for y, z in (p_a, p_b, p_c, p_d)]
            vs_p = [tmp_cap.verts.new((cx + hx, y, z)) for y, z in (p_a, p_b, p_c, p_d)]
            tmp_cap.faces.new(vs_p)
            tmp_cap.faces.new(list(reversed(vs_n)))
            for k in range(4):
                nk = (k + 1) % 4
                tmp_cap.faces.new((vs_n[k], vs_n[nk], vs_p[nk], vs_p[k]))
        bmesh.ops.recalc_face_normals(tmp_cap, faces=tmp_cap.faces)
        _merge_bm(bm_yaw_brass, tmp_cap)

        # Trunnion cap flange bolts (front & back)
        for by in (-0.17, 0.17):
            bm_add_rivet(
                bm_yaw_brass,
                Vector((cx, by, CANNON_PITCH_Z + 0.03)),
                Vector((0.0, 0.0, 1.0)),
                radius=0.025,
                height=0.024,
                segments=4,
            )

        # Rear carriage cheek boss (visible directly from rear player camera!)
        bm_add_prism_along_axis(
            bm_strap,
            Vector((cx - side * 0.01, 0.68, 0.28)),
            Vector((cx + side * 0.01, 0.68, 0.28)),
            0.052,
            0.052,
            segments=6,
        )

    # Low front & rear cedar transom cross-beams (clear beneath barrel swing)
    bm_add_beveled_box(bm_wood, (1.14, 0.15, 0.11), center=(0.0, -0.40, 0.19), bevel_offset=0.015)
    bm_add_beveled_box(bm_wood, (1.14, 0.14, 0.10), center=(0.0, 0.57, 0.18), bevel_offset=0.015)
    finalize_bmesh_object("Yaw_Carriage_Wood", bm_wood, mat_wood, parent=cannon_yaw, split_angle_deg=42.0)

    # --- CANNON_YAW: Twin Spoked Bronze Elevation Wheels (seated cleanly on gold turntable collar z = 0.168) ---
    wheel_y = -0.14
    wheel_r = 0.275
    wheel_z = 0.168 + wheel_r  # bottom rests strictly atop gold turntable collar (z = 0.168)
    wheel_bm_gold = bmesh.new()

    for side in (-1.0, 1.0):
        wx = side * 0.805
        # Main bronze wheel rim (outer radius 0.275, inner 0.212, clean beveled 4-ring cross section)
        tmp_rim = bmesh.new()
        seg = 16
        profile_xr = [
            (-0.054, 0.212),
            (-0.054, 0.275),
            (0.054, 0.275),
            (0.054, 0.212),
            (-0.054, 0.212),
        ]
        rings = []
        for x_off, rad in profile_xr:
            ring = []
            for i in range(seg):
                ang = 2.0 * math.pi * i / seg
                ring.append(tmp_rim.verts.new((wx + x_off, wheel_y + rad * math.cos(ang), wheel_z + rad * math.sin(ang))))
            rings.append(ring)
        for ri in range(len(rings) - 1):
            r0, r1 = rings[ri], rings[ri + 1]
            for i in range(seg):
                ni = (i + 1) % seg
                tmp_rim.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
        bmesh.ops.recalc_face_normals(tmp_rim, faces=tmp_rim.faces)
        _merge_bm(bm_strap, tmp_rim)

        # Inner gold hub plate on outward wheel face
        bm_add_prism_along_axis(
            wheel_bm_gold,
            Vector((wx + side * 0.050, wheel_y, wheel_z)),
            Vector((wx + side * 0.068, wheel_y, wheel_z)),
            0.086,
            0.070,
            segments=10,
        )
        # Brass axle nut sticking cleanly outward
        bm_add_prism_along_axis(
            bm_yaw_brass,
            Vector((wx + side * 0.064, wheel_y, wheel_z)),
            Vector((wx + side * 0.106, wheel_y, wheel_z)),
            0.042,
            0.032,
            segments=6,
        )
        # Inner axle sleeve bridging cheek (0.695) to wheel (0.805)
        bm_add_prism_along_axis(
            bm_strap,
            Vector((side * 0.68, wheel_y, wheel_z)),
            Vector((wx + side * 0.03, wheel_y, wheel_z)),
            0.068,
            0.068,
            segments=8,
        )

        # 6 stout tapered bronze spokes + gold rim studs
        for sp in range(6):
            ang = 2.0 * math.pi * sp / 6.0 + math.pi / 6.0
            dy = math.cos(ang)
            dz = math.sin(ang)
            p_in = Vector((wx, wheel_y + 0.06 * dy, wheel_z + 0.06 * dz))
            p_out = Vector((wx, wheel_y + 0.220 * dy, wheel_z + 0.220 * dz))
            bm_add_prism_along_axis(bm_strap, p_in, p_out, 0.028, 0.022, segments=4, cap_ends=False)
            bm_add_rivet(
                wheel_bm_gold,
                Vector((wx + side * 0.054, wheel_y + 0.244 * dy, wheel_z + 0.244 * dz)),
                Vector((side, 0.0, 0.0)),
                radius=0.018,
                height=0.014,
                segments=4,
            )

    finalize_bmesh_object("Yaw_Wheels_Straps_Bronze", bm_strap, mat_bronze, parent=cannon_yaw, split_angle_deg=38.0)
    finalize_bmesh_object("Yaw_WheelTrim_Gold", wheel_bm_gold, mat_gold, parent=cannon_yaw, split_angle_deg=42.0)
    finalize_bmesh_object("Yaw_Hardware_Brass", bm_yaw_brass, mat_brass, parent=cannon_yaw, split_angle_deg=42.0)

    # --- CANNON_PITCH: Rotating Trunnion Pins ---
    bm_trunnion = bmesh.new()
    for side in (-1.0, 1.0):
        bm_add_prism_along_axis(
            bm_trunnion,
            Vector((side * 0.45, 0.0, 0.0)),
            Vector((side * 0.740, 0.0, 0.0)),
            0.090,
            0.088,
            segments=10,
        )
        bm_add_prism_along_axis(
            bm_trunnion,
            Vector((side * 0.735, 0.0, 0.0)),
            Vector((side * 0.770, 0.0, 0.0)),
            0.072,
            0.044,
            segments=8,
        )
    finalize_bmesh_object("Pitch_Trunnions_Brass", bm_trunnion, mat_brass, parent=cannon_pitch, split_angle_deg=42.0)

    # --- CANNON_BARREL: Tapered Multi-Stage Royal Crimson Barrel (aims along -Y, muzzle tip = -1.48) ---
    b_seg = 16
    bm_barrel = bmesh.new()
    barrel_profile = [
        (0.67, 0.14),   # breech dome base (meets cascabel neck)
        (0.62, 0.30),
        (0.55, 0.41),
        (0.46, 0.465),  # breech shoulder
        (0.32, 0.495),
        (0.14, 0.530),
        (-0.04, 0.542), # thickest belly over trunnion pivot
        (-0.24, 0.515),
        (-0.46, 0.478),
        (-0.70, 0.440),
        (-0.92, 0.412), # neck sleeve seats here cleanly
        (-1.14, 0.398),
        (-1.26, 0.405),
    ]
    bm_add_lathe_y(bm_barrel, barrel_profile, segments=b_seg, cap_start=True, cap_end=False)
    finalize_bmesh_object("Barrel_Body_Red", bm_barrel, mat_red, parent=cannon_barrel, split_angle_deg=46.0)

    # Lapis-blue decorative royal enamel sleeve around chase/neck
    bm_neck_blue = bmesh.new()
    bm_add_lathe_y(
        bm_neck_blue,
        [
            (-0.84, 0.408),
            (-0.84, 0.442),
            (-0.86, 0.448),
            (-1.12, 0.422),
            (-1.14, 0.415),
            (-1.14, 0.388),
        ],
        segments=b_seg,
        cap_start=False,
        cap_end=False,
    )
    finalize_bmesh_object("Barrel_Neck_Blue", bm_neck_blue, mat_blue, parent=cannon_barrel, split_angle_deg=42.0)

    # Flared dark-bronze reinforced muzzle collar + inner throat bevel (y = -1.22 -> -1.425)
    bm_muzzle_bronze = bmesh.new()
    bm_add_lathe_y(
        bm_muzzle_bronze,
        [
            (-1.22, 0.385),
            (-1.22, 0.445),
            (-1.26, 0.482),
            (-1.33, 0.488),
            (-1.39, 0.525),
            (-1.425, 0.530),
            (-1.425, 0.352),
        ],
        segments=b_seg,
        cap_start=False,
        cap_end=False,
    )
    finalize_bmesh_object("Barrel_Muzzle_Bronze", bm_muzzle_bronze, mat_bronze, parent=cannon_barrel, split_angle_deg=40.0)

    # 3 embossed burnished-gold reinforcing bands + flared muzzle lip ring ending EXACTLY at y = -1.48!
    # + ornate rear breech collar + spherical cascabel finial!
    bm_b_gold = bmesh.new()
    bm_add_ring_y(bm_b_gold, 0.31, 0.40, 0.455, 0.532, bevel=0.018, segments=b_seg)
    bm_add_ring_y(bm_b_gold, -0.26, -0.17, 0.480, 0.558, bevel=0.018, segments=b_seg)
    bm_add_ring_y(bm_b_gold, -0.84, -0.76, 0.408, 0.478, bevel=0.016, segments=b_seg)
    bm_add_ring_y(bm_b_gold, -1.20, -1.14, 0.390, 0.458, bevel=0.014, segments=b_seg)

    # Flared reinforced gold muzzle lip ring — front face sits strictly at CANNON_MUZZLE_Y = -1.48
    bm_add_lathe_y(
        bm_b_gold,
        [
            (-1.410, 0.342),
            (-1.410, 0.542),
            (-1.430, 0.556),
            (-1.464, 0.548),
            (CANNON_MUZZLE_Y, 0.512),
            (CANNON_MUZZLE_Y, 0.368),
            (-1.464, 0.342),
        ],
        segments=b_seg,
    )

    # Ornate rear breech dome collar + neck + spherical cascabel finial (hero rear silhouette!)
    bm_add_lathe_y(
        bm_b_gold,
        [
            (0.640, 0.165),
            (0.675, 0.145),
            (0.705, 0.082),
            (0.734, 0.105),
            (0.768, 0.130),
            (0.804, 0.112),
            (0.830, 0.056),
            (0.838, 0.004),
        ],
        segments=12,
        cap_end=True,
    )
    # Dorsal gold bead sight at forward end of barrel
    bm_add_prism_along_axis(
        bm_b_gold,
        Vector((0.0, -1.06, 0.422)),
        Vector((0.0, -1.06, 0.488)),
        0.032,
        0.016,
        segments=6,
    )
    bm_add_lathe_z(
        bm_b_gold,
        [(-0.028, 0.008), (0.0, 0.034), (0.032, 0.006)],
        segments=6,
        cap_bottom=True,
        cap_top=True,
    )
    # Translate newly added bead verts to front sight post
    for v in list(bm_b_gold.verts)[-18:]:
        v.co += Vector((0.0, -1.06, 0.504))
    finalize_bmesh_object("Barrel_Bands_Gold", bm_b_gold, mat_gold, parent=cannon_barrel, split_angle_deg=44.0)

    # Dorsal antique-brass sight rail, rear notch block & reinforcing band rivets
    bm_b_brass = bmesh.new()
    bm_add_beveled_box(bm_b_brass, (0.095, 0.24, 0.038), center=(0.0, 0.20, 0.535), rot_euler=(-0.18, 0.0, 0.0), bevel_offset=0.008)
    for sx in (-0.048, 0.048):
        bm_add_beveled_box(bm_b_brass, (0.038, 0.056, 0.085), center=(sx, 0.22, 0.575), bevel_offset=0.007)
    bm_add_beveled_box(bm_b_brass, (0.086, 0.14, 0.034), center=(0.0, -1.06, 0.426), rot_euler=(0.08, 0.0, 0.0), bevel_offset=0.007)

    # Tiny brass rivets embossed on rear & mid gold bands (6 each, clean 4-sided pyramid studs)
    for band_y, band_r, cnt in ((0.355, 0.532, 6), (-0.215, 0.558, 6)):
        for i in range(cnt):
            ang = 2.0 * math.pi * (i + 0.5) / cnt
            if band_y > 0.0 and abs(ang - math.pi * 0.5) < 0.28:
                continue
            pos = Vector((band_r * math.cos(ang), band_y, band_r * math.sin(ang)))
            nrm = Vector((math.cos(ang), 0.0, math.sin(ang)))
            bm_add_rivet(bm_b_brass, pos, nrm, radius=0.022, height=0.017, segments=4)

    finalize_bmesh_object("Barrel_Sight_Rivets_Brass", bm_b_brass, mat_brass, parent=cannon_barrel, split_angle_deg=42.0)

    # Dark interior bore cavity (inward-facing hollow sleeve + back cap facing -Y out the muzzle)
    bm_bore = bmesh.new()
    bm_add_lathe_y(
        bm_bore,
        [
            (-1.466, 0.344),
            (-1.410, 0.338),
            (-1.020, 0.312),
        ],
        segments=b_seg,
        cap_start=False,
        cap_end=True,
    )
    bmesh.ops.recalc_face_normals(bm_bore, faces=bm_bore.faces)
    bmesh.ops.reverse_faces(bm_bore, faces=bm_bore.faces)
    bore_mesh = bpy.data.meshes.new("Barrel_Bore_Cavity")
    bm_bore.to_mesh(bore_mesh)
    bm_bore.free()
    bore_obj = bpy.data.objects.new("Barrel_Bore_Cavity", bore_mesh)
    bpy.context.collection.objects.link(bore_obj)
    bore_obj.data.materials.append(mat_bore)
    for poly in bore_mesh.polygons:
        poly.use_smooth = True
    bore_obj.parent = cannon_barrel

    export_glb(os.path.join(OUT_DIR, "arcade_cannon.glb"))


# ==============================================================================
# 2. Bulging 16-Stave TNT Powder Keg (prop_tnt_barrel.glb)
# ==============================================================================

def _keg_radius(t: float) -> float:
    """Bulging barrel profile radius for normalized height t in [-1, 1]."""
    return 0.415 - 0.082 * (t * t)


def build_tnt_barrel() -> None:
    reset_scene()

    mat_stave_a = make_pbr_mat(
        "TNT_Stave_Crimson", (0.76, 0.06, 0.07), metallic=0.06, roughness=0.33, coat=0.45, coat_roughness=0.16
    )
    mat_stave_b = make_pbr_mat(
        "TNT_Stave_DeepRed", (0.56, 0.038, 0.048), metallic=0.06, roughness=0.38, coat=0.38, coat_roughness=0.20
    )
    mat_wood_dark = make_pbr_mat(
        "TNT_Wood_Dark", (0.20, 0.10, 0.058), metallic=0.04, roughness=0.58, specular=0.32
    )
    mat_bronze = make_pbr_mat(
        "TNT_Hoops_Bronze", (0.24, 0.19, 0.14), metallic=0.80, roughness=0.34, specular=0.55
    )
    mat_gold = make_pbr_mat(
        "TNT_Gold", (0.98, 0.75, 0.17), metallic=0.86, roughness=0.20,
        emission=(0.92, 0.56, 0.06), emission_strength=0.09,
    )
    mat_seal_dark = make_pbr_mat(
        "TNT_Seal_Dark", (0.09, 0.06, 0.06), metallic=0.18, roughness=0.34, specular=0.48
    )
    mat_cork = make_pbr_mat(
        "TNT_Cork", (0.66, 0.47, 0.27), metallic=0.0, roughness=0.86, specular=0.22
    )
    mat_fuse = make_pbr_mat(
        "TNT_Fuse", (0.82, 0.73, 0.54), metallic=0.0, roughness=0.86, specular=0.20
    )
    mat_spark = make_pbr_mat(
        "TNT_Spark", (1.0, 0.78, 0.16), metallic=0.0, roughness=0.12,
        emission=(1.0, 0.50, 0.05), emission_strength=3.4,
    )

    objs: list[bpy.types.Object] = []

    # 16 real curved wooden staves with chamfered outer seams alternating bright/deep crimson
    bm_stave_a = bmesh.new()
    bm_stave_b = bmesh.new()
    n_staves = 16
    z_bot, z_top = -0.42, 0.42
    v_steps = 6
    d_ang = 2.0 * math.pi / n_staves
    gap = 0.020  # narrow angular gap produces crisp sunlight-catching plank seams

    for s_idx in range(n_staves):
        target_bm = bm_stave_a if s_idx % 2 == 0 else bm_stave_b
        a0 = s_idx * d_ang + gap * 0.5
        a1 = (s_idx + 1) * d_ang - gap * 0.5
        a_mid = 0.5 * (a0 + a1)
        thick = 0.044

        rings = []
        for vi in range(v_steps + 1):
            frac = vi / v_steps
            t = -1.0 + 2.0 * frac
            z = z_bot + (z_top - z_bot) * frac
            ro = _keg_radius(t)
            ri = ro - thick
            # 4-corner beveled cross section per stave (outer flat crown slightly proud at midpoint)
            ro_mid = ro + 0.008
            ring = [
                target_bm.verts.new((ri * math.cos(a0), ri * math.sin(a0), z)),
                target_bm.verts.new((ro * math.cos(a0), ro * math.sin(a0), z)),
                target_bm.verts.new((ro_mid * math.cos(a_mid), ro_mid * math.sin(a_mid), z)),
                target_bm.verts.new((ro * math.cos(a1), ro * math.sin(a1), z)),
                target_bm.verts.new((ri * math.cos(a1), ri * math.sin(a1), z)),
            ]
            rings.append(ring)

        for vi in range(v_steps):
            r0, r1 = rings[vi], rings[vi + 1]
            for k in range(5):
                nk = (k + 1) % 5
                target_bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
        target_bm.faces.new(list(reversed(rings[0])))
        target_bm.faces.new(rings[-1])

    objs.append(finalize_bmesh_object("TNT_Staves_Crimson", bm_stave_a, mat_stave_a, split_angle_deg=34.0))
    objs.append(finalize_bmesh_object("TNT_Staves_DeepRed", bm_stave_b, mat_stave_b, split_angle_deg=34.0))

    # Beveled dark-wood top & bottom chimes/rims + recessed flat planked lids
    bm_wood = bmesh.new()
    for sz in (-1.0, 1.0):
        z_outer = sz * 0.425
        z_lip = sz * 0.365
        z_lid = sz * 0.358
        if sz > 0:
            bm_add_ring_z(bm_wood, z_lip, z_outer, 0.285, 0.358, bevel=0.015, segments=16)
            bm_add_lathe_z(
                bm_wood,
                [(z_lid - 0.03, 0.312), (z_lid, 0.312)],
                segments=16, cap_bottom=True, cap_top=True,
            )
        else:
            bm_add_ring_z(bm_wood, z_outer, z_lip, 0.285, 0.358, bevel=0.015, segments=16)
            bm_add_lathe_z(
                bm_wood,
                [(z_lid, 0.312), (z_lid + 0.03, 0.312)],
                segments=16, cap_bottom=True, cap_top=True,
            )
    objs.append(finalize_bmesh_object("TNT_Chimes_Lids_Wood", bm_wood, mat_wood_dark, split_angle_deg=36.0))

    # 3 thick dark-bronze riveted barrel hoops wrapping tightly over the bulging staves
    bm_hoops = bmesh.new()
    bm_gold = bmesh.new()
    hoop_specs = [
        (-0.33, 0.056),  # lower hoop
        (0.00, 0.064),   # center hoop (wider, anchors blast seals)
        (0.32, 0.056),   # upper hoop
    ]
    for hz, hh in hoop_specs:
        t = hz / 0.42
        r_surf = _keg_radius(t) + 0.005
        bm_add_ring_z(bm_hoops, hz - hh * 0.5, hz + hh * 0.5, r_surf - 0.014, r_surf + 0.022, bevel=0.009, segments=20)
        # 8 tiny gold dome rivets around each hoop
        for ri in range(8):
            ang = 2.0 * math.pi * (ri + 0.5) / 8.0
            # Avoid clipping right underneath front/back octagonal seals on center hoop
            if abs(hz) < 0.01 and (abs(math.cos(ang)) < 0.45):
                continue
            r_riv = r_surf + 0.021
            bm_add_rivet(
                bm_gold,
                Vector((r_riv * math.cos(ang), r_riv * math.sin(ang), hz)),
                Vector((math.cos(ang), math.sin(ang), 0.0)),
                radius=0.017,
                height=0.014,
                segments=5,
            )
    objs.append(finalize_bmesh_object("TNT_Hoops_Bronze", bm_hoops, mat_bronze, split_angle_deg=38.0))

    # Embossed golden octagonal warning/blast seal plates on front (-Y) and back (+Y)
    bm_seal_dark = bmesh.new()
    for side in (-1.0, 1.0):
        sy = side * 0.428
        bm_add_oct_prism_y(bm_gold, sy, thickness=0.036, radius=0.178, segments=8, bevel_offset=0.012)
        bm_add_oct_prism_y(bm_seal_dark, sy + side * 0.014, thickness=0.020, radius=0.132, segments=8, bevel_offset=0.006)
        # Raised 8-point stylized blast-star emblem inside the seal (zero text/font issues)
        for ray_i in range(8):
            ang = 2.0 * math.pi * ray_i / 8.0
            r_len = 0.098 if ray_i % 2 == 0 else 0.068
            p0 = Vector((0.0, sy + side * 0.026, 0.0))
            p1 = Vector((r_len * math.cos(ang), sy + side * 0.026, r_len * math.sin(ang)))
            bm_add_prism_along_axis(bm_gold, p0, p1, 0.024, 0.006, segments=4, cap_ends=True)
        # Central warning spark dot
        bm_add_prism_along_axis(
            bm_gold,
            Vector((0.0, sy + side * 0.018, 0.0)),
            Vector((0.0, sy + side * 0.036, 0.0)),
            0.038,
            0.028,
            segments=8,
        )
    objs.append(finalize_bmesh_object("TNT_SealPlates_Gold", bm_gold, mat_gold, split_angle_deg=36.0))
    objs.append(finalize_bmesh_object("TNT_SealInlay_Dark", bm_seal_dark, mat_seal_dark, split_angle_deg=36.0))

    # Top cork bung stopper (slightly offset for authentic coopered barrel charm)
    bm_cork = bmesh.new()
    bm_add_prism_along_axis(
        bm_cork,
        Vector((0.145, 0.075, 0.348)),
        Vector((0.145, 0.075, 0.415)),
        0.050,
        0.043,
        segments=10,
    )
    objs.append(finalize_bmesh_object("TNT_Cork_Bung", bm_cork, mat_cork, split_angle_deg=42.0))

    # Curved braided tan rope fuse sweeping up from top lid center
    bm_fuse = bmesh.new()
    fuse_pts = [
        Vector((0.00, 0.00, 0.348)),
        Vector((0.01, -0.01, 0.405)),
        Vector((0.04, -0.03, 0.460)),
        Vector((0.09, -0.05, 0.495)),
        Vector((0.135, -0.06, 0.505)),
    ]
    fuse_segs = 8
    rings = []
    for idx, pt in enumerate(fuse_pts):
        if idx == 0:
            tangent = (fuse_pts[1] - fuse_pts[0]).normalized()
        elif idx == len(fuse_pts) - 1:
            tangent = (fuse_pts[-1] - fuse_pts[-2]).normalized()
        else:
            tangent = (fuse_pts[idx + 1] - fuse_pts[idx - 1]).normalized()
        up_ref = Vector((0.0, 1.0, 0.0)) if abs(tangent.y) < 0.85 else Vector((1.0, 0.0, 0.0))
        u = tangent.cross(up_ref).normalized()
        v = tangent.cross(u).normalized()
        twist = idx * 0.72
        rad_base = 0.024 - idx * 0.0012
        ring = []
        for k in range(fuse_segs):
            ang = twist + 2.0 * math.pi * k / fuse_segs
            # Subtle 2-strand braid pinch modulation
            r_mod = rad_base * (1.0 + 0.22 * math.sin(2.0 * ang))
            ring.append(bm_fuse.verts.new(pt + (u * math.cos(ang) + v * math.sin(ang)) * r_mod))
        rings.append(ring)
    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for k in range(fuse_segs):
            nk = (k + 1) % fuse_segs
            bm_fuse.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
    bm_fuse.faces.new(list(reversed(rings[0])))
    bm_fuse.faces.new(rings[-1])
    objs.append(finalize_bmesh_object("TNT_Fuse_Rope", bm_fuse, mat_fuse, split_angle_deg=45.0))

    # Bright faceted glowing orange-gold ember tip (named TntSpark for easy Godot animation hook!)
    bm_spark = bmesh.new()
    tip = fuse_pts[-1]
    bmesh.ops.create_icosphere(bm_spark, subdivisions=1, radius=0.056)
    for v in bm_spark.verts:
        d = v.co.normalized()
        spike = 1.48 if (abs(d.x) > 0.7 or abs(d.y) > 0.7 or abs(d.z) > 0.7) else 0.78
        v.co = tip + d * (0.048 * spike)
    objs.append(finalize_bmesh_object("TntSpark", bm_spark, mat_spark, smooth=False, split_angle_deg=None))

    # Center cleanly at origin with total height ~1.00m (diameter ends up ~0.86m)
    apply_static_prop_centering(objs, target_height=1.00)
    export_glb(os.path.join(OUT_DIR, "prop_tnt_barrel.glb"))


# ==============================================================================
# 3. Egyptian Pharaoh Treasure Relic Chest (prop_gold_relic.glb)
# ==============================================================================

def build_gold_relic() -> None:
    reset_scene()

    mat_gold = make_pbr_mat(
        "Relic_Gold", (0.99, 0.78, 0.18), metallic=0.88, roughness=0.18,
        emission=(0.90, 0.58, 0.08), emission_strength=0.09,
    )
    mat_gold_warm = make_pbr_mat(
        "Relic_Gold_Satin", (0.74, 0.49, 0.11), metallic=0.76, roughness=0.32, specular=0.55
    )
    mat_sand = make_pbr_mat(
        "Relic_Sandstone", (0.76, 0.59, 0.34), metallic=0.02, roughness=0.66, specular=0.28
    )
    mat_lapis = make_pbr_mat(
        "Relic_Lapis", (0.035, 0.18, 0.72), metallic=0.18, roughness=0.22, coat=0.65, coat_roughness=0.12
    )
    mat_bronze = make_pbr_mat(
        "Relic_Bronze", (0.25, 0.18, 0.11), metallic=0.76, roughness=0.36, specular=0.52
    )
    mat_gem = make_pbr_mat(
        "Relic_Gem", (0.10, 0.94, 0.88), metallic=0.20, roughness=0.08,
        emission=(0.04, 0.62, 0.66), emission_strength=1.65,
    )

    objs: list[bpy.types.Object] = []
    bm_gold = bmesh.new()
    bm_gold_warm = bmesh.new()
    bm_sand = bmesh.new()
    bm_lapis = bmesh.new()
    bm_bronze = bmesh.new()
    bm_gem = bmesh.new()

    # 1. Stepped lion-paw plinth feet (4 corners, grounded at z = -0.50)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            fx, fy = sx * 0.36, sy * 0.29
            # Lower wide paw pad
            bm_add_beveled_box(bm_gold, (0.21, 0.18, 0.058), center=(fx, fy, -0.471), bevel_offset=0.014)
            # Upper ankle cuff stepped inward slightly
            bm_add_beveled_box(bm_gold, (0.165, 0.145, 0.068), center=(sx * 0.34, sy * 0.27, -0.415), bevel_offset=0.012)
            # Stylized front/back toe knuckles (3 ridges along Y face)
            for tx in (-0.055, 0.0, 0.055):
                bm_add_beveled_box(
                    bm_gold_warm,
                    (0.042, 0.045, 0.046),
                    center=(fx + tx, fy + sy * 0.075, -0.476),
                    bevel_offset=0.010,
                )

    # 2. Dark bronze base skirt & lower gold plinth molding
    bm_add_beveled_box(bm_bronze, (0.76, 0.62, 0.048), center=(0.0, 0.0, -0.405), bevel_offset=0.010)
    bm_add_beveled_box(bm_gold, (0.85, 0.71, 0.068), center=(0.0, 0.0, -0.352), bevel_offset=0.014)

    # 3. Tapered trapezoidal warm sandstone lower body (z = -0.32 -> +0.07)
    tmp_body = bmesh.new()
    z0, z1 = -0.32, 0.07
    bx0, by0 = 0.39, 0.315
    bx1, by1 = 0.435, 0.355
    vb = [
        tmp_body.verts.new((-bx0, -by0, z0)),
        tmp_body.verts.new((bx0, -by0, z0)),
        tmp_body.verts.new((bx0, by0, z0)),
        tmp_body.verts.new((-bx0, by0, z0)),
    ]
    vt = [
        tmp_body.verts.new((-bx1, -by1, z1)),
        tmp_body.verts.new((bx1, -by1, z1)),
        tmp_body.verts.new((bx1, by1, z1)),
        tmp_body.verts.new((-bx1, by1, z1)),
    ]
    tmp_body.faces.new(list(reversed(vb)))
    tmp_body.faces.new(vt)
    for k in range(4):
        nk = (k + 1) % 4
        tmp_body.faces.new((vb[k], vb[nk], vt[nk], vt[k]))
    bmesh.ops.recalc_face_normals(tmp_body, faces=tmp_body.faces)
    _merge_bm(bm_sand, tmp_body)

    # 4. Chamfered burnished-gold corner pillars hugging the tapered body slope
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            p_bot = Vector((sx * (bx0 - 0.015), sy * (by0 - 0.015), z0 - 0.01))
            p_top = Vector((sx * (bx1 - 0.015), sy * (by1 - 0.015), z1 + 0.02))
            bm_add_prism_along_axis(bm_gold, p_bot, p_top, 0.078, 0.088, segments=8, cap_ends=True)
            # Small bronze base ring on each pillar
            bm_add_prism_along_axis(
                bm_bronze,
                p_bot,
                p_bot.lerp(p_top, 0.14),
                0.086,
                0.086,
                segments=8,
            )

    # 5. Recessed deep-lapis-blue decorative panels on ALL 4 faces with gold bevel frames
    tilt_y = math.atan2(by1 - by0, z1 - z0)
    tilt_x = math.atan2(bx1 - bx0, z1 - z0)
    for sy in (-1.0, 1.0):
        # Front & back wide lapis panels
        bm_add_beveled_box(
            bm_gold,
            (0.60, 0.036, 0.255),
            center=(0.0, sy * 0.340, -0.125),
            rot_euler=(-sy * tilt_y, 0.0, 0.0),
            bevel_offset=0.010,
        )
        bm_add_beveled_box(
            bm_lapis,
            (0.52, 0.032, 0.185),
            center=(0.0, sy * 0.348, -0.125),
            rot_euler=(-sy * tilt_y, 0.0, 0.0),
            bevel_offset=0.008,
        )

    for sx in (-1.0, 1.0):
        # Left & right side lapis panels
        bm_add_beveled_box(
            bm_gold,
            (0.036, 0.44, 0.255),
            center=(sx * 0.418, 0.0, -0.125),
            rot_euler=(0.0, sx * tilt_x, 0.0),
            bevel_offset=0.010,
        )
        bm_add_beveled_box(
            bm_lapis,
            (0.032, 0.36, 0.185),
            center=(sx * 0.426, 0.0, -0.125),
            rot_euler=(0.0, sx * tilt_x, 0.0),
            bevel_offset=0.008,
        )
        # Side gold carrying bar handle accent
        bm_add_prism_along_axis(
            bm_gold,
            Vector((sx * 0.468, -0.10, -0.11)),
            Vector((sx * 0.468, 0.10, -0.11)),
            0.022,
            0.022,
            segments=8,
        )

    # 6. Upper chest cornice lip & bronze lid-seam groove
    bm_add_beveled_box(bm_gold, (0.94, 0.78, 0.068), center=(0.0, 0.0, 0.088), bevel_offset=0.015)
    bm_add_beveled_box(bm_bronze, (0.86, 0.70, 0.024), center=(0.0, 0.0, 0.130), bevel_offset=0.006)

    # 7. Bevelled stepped domed royal shrine lid (satin gold shell + lapis inlays + gold ridge)
    bm_add_beveled_box(bm_gold, (0.91, 0.75, 0.056), center=(0.0, 0.0, 0.165), bevel_offset=0.014)

    # Vaulted arched lid cross-section extruded along X
    lid_pts_yz = [
        (-0.34, 0.185),
        (-0.31, 0.255),
        (-0.22, 0.318),
        (-0.09, 0.348),
        (0.09, 0.348),
        (0.22, 0.318),
        (0.31, 0.255),
        (0.34, 0.185),
    ]
    bm_add_extruded_polygon_x(bm_gold_warm, lid_pts_yz, x_center=0.0, thickness=0.84, bevel_offset=0.016)

    # Twin burnished-gold lid strap ribs + end frame collars
    for rx in (-0.39, -0.18, 0.18, 0.39):
        rib_pts = [(y * 1.03, z + 0.012) for y, z in lid_pts_yz]
        rib_w = 0.058 if abs(rx) > 0.3 else 0.044
        bm_add_extruded_polygon_x(bm_gold, rib_pts, x_center=rx, thickness=rib_w, bevel_offset=0.010)

    # Recessed lapis-blue arched stripe inlays across the front & back slopes of the lid
    for sy in (-1.0, 1.0):
        bm_add_beveled_box(
            bm_lapis,
            (0.68, 0.036, 0.072),
            center=(0.0, sy * 0.278, 0.276),
            rot_euler=(sy * 0.60, 0.0, 0.0),
            bevel_offset=0.008,
        )

    # Central raised burnished-gold crown ridge running left-to-right atop the lid
    bm_add_beveled_box(bm_gold, (0.86, 0.16, 0.054), center=(0.0, 0.0, 0.362), bevel_offset=0.014)

    # 8. Embossed Winged-Sun Solar Medallion Clasps on BOTH front (-Y) and back (+Y)
    for sy in (-1.0, 1.0):
        cy = sy * 0.388
        cz = 0.075
        # Solar disc outer gold bezel
        bm_add_prism_along_axis(
            bm_gold,
            Vector((0.0, cy - sy * 0.018, cz)),
            Vector((0.0, cy + sy * 0.032, cz)),
            0.095,
            0.082,
            segments=12,
        )
        # Small turquoise cabochon jewel inside the solar clasp center
        bm_add_prism_along_axis(
            bm_gem,
            Vector((0.0, cy + sy * 0.024, cz)),
            Vector((0.0, cy + sy * 0.050, cz)),
            0.048,
            0.026,
            segments=8,
        )
        # Stepped Pharaoh winged feathers flanking left & right (3 tiers each side!)
        for wx in (-1.0, 1.0):
            feather_specs = [
                (0.145, 0.018, 0.165, 0.042, 0.14),
                (0.132, -0.020, 0.132, 0.036, -0.06),
                (0.112, -0.052, 0.095, 0.030, -0.22),
            ]
            for fx_off, fz_off, flen, fh, frot in feather_specs:
                bm_add_beveled_box(
                    bm_gold,
                    (flen, 0.032, fh),
                    center=(wx * fx_off, cy + sy * 0.008, cz + fz_off),
                    rot_euler=(0.0, -wx * frot, 0.0),
                    bevel_offset=0.008,
                )

    # 9. Flared 6-petal Gold Lotus Bezel & Glowing Turquoise Scarab-Gem Finial (named RelicJewel!)
    # Base collar
    bm_add_ring_z(bm_gold, 0.376, 0.415, 0.040, 0.118, bevel=0.012, segments=12)
    # 6 outward-flared gold lotus petals cradling the scarab gem
    for pi in range(6):
        ang = 2.0 * math.pi * pi / 6.0
        px = 0.088 * math.cos(ang)
        py = 0.088 * math.sin(ang)
        tmp_petal = bmesh.new()
        bmesh.ops.create_cube(tmp_petal, size=1.0)
        bmesh.ops.scale(tmp_petal, vec=Vector((0.068, 0.026, 0.095)), verts=tmp_petal.verts)
        bmesh.ops.bevel(tmp_petal, geom=list(tmp_petal.edges), offset=0.009, segments=1, affect="EDGES", clamp_overlap=True)
        rot_tilt = Euler((0.52, 0.0, ang + math.pi * 0.5), "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp_petal, matrix=Matrix.Translation((px, py, 0.432)) @ rot_tilt, verts=tmp_petal.verts)
        _merge_bm(bm_gold, tmp_petal)

    # Faceted glowing turquoise scarab-gem finial seated snugly inside the lotus bezel
    tmp_scarab = bmesh.new()
    bm_add_lathe_z(
        tmp_scarab,
        [
            (0.398, 0.036),
            (0.428, 0.084),
            (0.466, 0.076),
            (0.496, 0.042),
            (0.506, 0.008),
        ],
        segments=8,
        cap_bottom=True,
        cap_top=True,
        phase=math.pi / 8.0,
    )
    for v in tmp_scarab.verts:
        v.co.x *= 1.25
        v.co.y *= 0.94
    _merge_bm(bm_gem, tmp_scarab)

    objs.append(finalize_bmesh_object("Relic_Frame_Gold", bm_gold, mat_gold, split_angle_deg=38.0))
    objs.append(finalize_bmesh_object("Relic_Lid_GoldSatin", bm_gold_warm, mat_gold_warm, split_angle_deg=38.0))
    objs.append(finalize_bmesh_object("Relic_Body_Sandstone", bm_sand, mat_sand, split_angle_deg=35.0))
    objs.append(finalize_bmesh_object("Relic_Panels_Lapis", bm_lapis, mat_lapis, split_angle_deg=36.0))
    objs.append(finalize_bmesh_object("Relic_Trim_Bronze", bm_bronze, mat_bronze, split_angle_deg=36.0))
    objs.append(finalize_bmesh_object("RelicJewel", bm_gem, mat_gem, smooth=False, split_angle_deg=None))

    # Center cleanly at origin with height = 1.00m (gives ~1.00m x 0.85m x 1.00m box!)
    apply_static_prop_centering(objs, target_height=1.00)
    export_glb(os.path.join(OUT_DIR, "prop_gold_relic.glb"))


def main() -> None:
    print("=== EGYSMASH Blender 4.0.2 Overhaul Asset Builder ===")
    build_arcade_cannon()
    build_tnt_barrel()
    build_gold_relic()
    print("=== ALL 3 GLB ASSETS EXPORTED SUCCESSFULLY ===")


if __name__ == "__main__":
    main()

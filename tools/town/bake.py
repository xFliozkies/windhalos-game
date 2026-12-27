"""blender -b --python bake.py [-- piece ...]   how open every point lies (levels 0 and 1) and the pictures of level 2, from work/raw.npz to work/baked_PIECE.npz
-- far [piece ...]   only the pictures. The near levels stay without baked shade, as the director knows them (2026-12-27), and so does the picture: near and far have to look alike
-- far cpu [piece ...]   the same without the graphics card, while somebody plays"""

import sys
from pathlib import Path

import bpy
import numpy as np

W = Path(__file__).resolve().parent / "work"
D = np.load(W / "raw.npz", allow_pickle=True)["d"].item()
want = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
FAR, CPU = "far" in want, "cpu" in want
want = [n for n in want if n not in ("far", "cpu")] or [n for n in D["pieces"] if not FAR or D["pieces"][n]["far"] is not None]
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
S.render.engine = "CYCLES"
pr = bpy.context.preferences.addons["cycles"].preferences
for kind in () if CPU else ("OPTIX", "CUDA"):
    try:
        pr.compute_device_type = kind
        pr.get_devices()
        for d in pr.devices:
            d.use = d.type == kind
        S.cycles.device = "GPU"
        break
    except TypeError:
        pass
S.world = bpy.data.worlds.new("w")
S.world.light_settings.distance = 1.6
z = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)


def picture(name):
    i = bpy.data.images.load(str(W / name))
    i.colorspace_settings.name = "Non-Color"
    i.alpha_mode = "CHANNEL_PACKED"
    return i


BASE, RELIEF = picture("base.png"), picture("relief.png")
LAYERS = D["layers"]


def obj(name, a, shift=(0, 0, 0)):
    p, n, t, l, c, f = a
    me = bpy.data.meshes.new(name)
    me.from_pydata((z(p + np.array(shift))).tolist(), [], f.tolist())
    me.normals_split_custom_set_from_vertices(z(n).tolist())
    # the shared picture is one high strip. A tile repeats, a strip does not: every face is moved into the first tile as far as it goes, the rest wraps in the shader below
    u = me.uv_layers.new(name="UV")
    u.data.foreach_set("uv", t[f.ravel()].astype(np.float32).ravel())
    col = np.concatenate([c, l[:, :1]], 1).astype(np.float32)
    me.color_attributes.new("Color", "FLOAT_COLOR", "POINT").data.foreach_set("color", col.ravel())
    k = np.stack([l[:, 1] == 3, l[:, 0], l[:, 1], 0 * l[:, 0] + 1], 1).astype(np.float32)
    me.color_attributes.new("Kind", "FLOAT_COLOR", "POINT").data.foreach_set("color", k.ravel())
    me.color_attributes.new("AO", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.ones(len(p) * 4, np.float32))
    o = bpy.data.objects.new(name, me)
    S.collection.objects.link(o)
    return o


def only(o):
    for x in S.objects:
        x.select_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def material():
    m = bpy.data.materials.new("hi")
    m.use_nodes = True
    t, N = m.node_tree, m.node_tree.nodes
    L = t.links.new

    def node(kind, *inputs, **k):
        x = N.new(kind)
        for a, b in k.items():
            setattr(x, a, b)
        for i, v in enumerate(inputs):
            if isinstance(v, (int, float, tuple)):
                x.inputs[i].default_value = v
            elif v is not None:
                L(v, x.inputs[i])
        return x

    math = lambda op, *a: node("ShaderNodeMath", *a, operation=op).outputs[0]
    uv = node("ShaderNodeSeparateXYZ", N.new("ShaderNodeUVMap").outputs[0])
    kind = node("ShaderNodeSeparateColor", node("ShaderNodeVertexColor", layer_name="Kind").outputs[0])
    v = math("FRACT", uv.outputs[1])
    v = math("ADD", math("MULTIPLY", v, 1 - 2 / 1024), 1 / 1024)
    at = math("SUBTRACT", 1.0, math("DIVIDE", math("ADD", math("ROUND", kind.outputs[1]), v), float(LAYERS)))
    co = node("ShaderNodeCombineXYZ", math("FRACT", uv.outputs[0]), at).outputs[0]
    b = node("ShaderNodeTexImage", co, image=BASE)
    r = node("ShaderNodeTexImage", co, image=RELIEF)
    color = node("ShaderNodeVertexColor", layer_name="Color").outputs[0]
    mul = node("ShaderNodeVectorMath", b.outputs[0], color, operation="MULTIPLY").outputs[0]
    mul = node("ShaderNodeVectorMath", mul, operation="SCALE")
    mul.inputs["Scale"].default_value = 1 / 0.6
    root = node("ShaderNodeVectorMath", mul.outputs[0], (0.5, 0.5, 0.5), operation="POWER").outputs[0]
    ao = node("ShaderNodeSeparateColor", node("ShaderNodeVertexColor", layer_name="AO").outputs[0])
    opened = math("MULTIPLY", b.outputs[1], ao.outputs[0])
    both = node("ShaderNodeCombineXYZ", opened, kind.outputs[0], 1.0).outputs[0]
    rs = node("ShaderNodeSeparateColor", r.outputs[0])
    nx, ny = (math("SUBTRACT", math("MULTIPLY", rs.outputs[i], 2.0), 1.0) for i in (0, 1))
    nz = math("SQRT", math("MAXIMUM", math("SUBTRACT", 1.0, math("ADD", math("MULTIPLY", nx, nx), math("MULTIPLY", ny, ny))), 0.0))
    full = node(
        "ShaderNodeCombineColor", rs.outputs[0], math("SUBTRACT", 1.0, rs.outputs[1]), math("ADD", math("MULTIPLY", nz, 0.5), 0.5)
    ).outputs[0]
    nm = node("ShaderNodeNormalMap", 1.0, full)
    bs = N["Principled BSDF"]
    L(nm.outputs[0], bs.inputs["Normal"])
    em = node("ShaderNodeEmission")
    return m, t, bs.outputs[0], em, root, both


HI, T, BSDF, EM, ROOT, BOTH = material()
OUT = HI.node_tree.nodes["Material Output"]


def ao(o, a, samples, name):
    if FAR:
        return np.ones(len(a[0]), np.float32)
    bpy.context.view_layer.update()
    only(o)
    o.data.color_attributes.active_color = o.data.color_attributes["AO"]
    S.render.bake.use_selected_to_active = False
    S.cycles.samples = samples
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    v = np.zeros(len(a[0]) * 4, np.float32)
    o.data.color_attributes["AO"].data.foreach_get("color", v)
    return v.reshape(-1, 4)[:, 0]


for name in want:
    for o in list(S.objects):
        bpy.data.objects.remove(o)
    for me in list(bpy.data.meshes):  # or they fill the memory of the card
        bpy.data.meshes.remove(me)
    P = D["pieces"][name]
    if P[0] is None:  # only leaves, they are pieces of their own
        continue
    out = {}
    ghosts = [obj("ghost", D["pieces"][g][1], s) for g, s in P["ghosts"]]
    if P["ground"] is not None:
        bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, P["ground"]))
        ghosts.append(bpy.context.object)
    for l in (0, 1):
        o = obj(f"L{l}", P[l])
        o.data.materials.append(HI)
        out[l] = ao(o, P[l], 192 if l == 0 else 96, name)
        if l == 1:
            bpy.data.objects.remove(o)
    for g in ghosts:
        bpy.data.objects.remove(g)
    lo = P["far"]
    if lo is not None:
        hi = [S.objects["L0"]]
        for g, s in P["ghosts"]:  # what stands beside it belongs in the picture: stones and slates of two pieces reach into each other
            hi.append(obj("beside", D["pieces"][g][0], s))
            hi[-1].data.materials.append(HI)
        o = obj("L2", lo)
        only(o)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=1.0, island_margin=0.03, area_weight=0.0, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        n = P["size"] * 4
        lm = bpy.data.materials.new("lo")
        lm.use_nodes = True
        o.data.materials.append(lm)
        im = lm.node_tree.nodes.new("ShaderNodeTexImage")
        lm.node_tree.nodes.active = im
        b = S.render.bake
        b.use_selected_to_active, b.cage_extrusion, b.max_ray_distance, b.margin, b.normal_space, b.use_clear = (
            True,
            0.16,
            0.45,
            0,
            "TANGENT",
            True,
        )
        for kind in ("color", "both", "normal", "joints"):
            i = bpy.data.images.new(kind, n, n, alpha=True, float_buffer=True, is_data=True)
            im.image = i
            for x in list(OUT.inputs[0].links):
                T.links.remove(x)
            if kind in ("normal", "joints"):
                T.links.new(BSDF, OUT.inputs[0])
            else:
                for x in list(EM.inputs[0].links):
                    T.links.remove(x)
                T.links.new(ROOT if kind == "color" else BOTH, EM.inputs[0])
                T.links.new(EM.outputs[0], OUT.inputs[0])
            for h in hi:
                h.select_set(True)
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            S.cycles.samples = 64 if kind == "joints" else 4
            S.world.light_settings.distance = 0.12 if kind == "joints" else 1.6
            bpy.ops.object.bake(type={"normal": "NORMAL", "joints": "AO"}.get(kind, "EMIT"))
            px = np.zeros(n * n * 4, np.float32)
            i.pixels.foreach_get(px)
            out[kind] = px.reshape(n, n, 4)[::-1].astype(np.float16)
            bpy.data.images.remove(i)
        assert (out["both"][..., 2] > 0.5).any(), f"{name}: the picture is empty. Was the memory of the card full?"
        uv = np.zeros(len(lo[5]) * 6, np.float32)
        o.data.uv_layers["UV"].data.foreach_get("uv", uv)
        out["uv"] = uv.reshape(-1, 2)
        for x in list(OUT.inputs[0].links):
            T.links.remove(x)
        T.links.new(BSDF, OUT.inputs[0])
        S.world.light_settings.distance = 1.6
    np.savez(W / f"baked_{name}.npz", **{str(k): v for k, v in out.items()})
    print("baked", name, flush=True)

"""Rebuild the sliding gate used on the coastal street with Blender in background mode."""

from pathlib import Path

import bpy


# Width and height in metres. The origin sits on the sill, positive Z is up.
# The garage faces -Y, which exports to +Z in Godot.
def build_gate():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    slots = {}
    for name in ("Aco_grafite", "Chapa_dobrada", "Zinco"):
        slots[name] = bpy.data.materials.new(name)

    vertices, faces, materials = [], [], []

    def section(xa, xb, profile, material):
        """Extrude a closed Y/Z profile along X."""
        base = len(vertices)
        for x in (xa, xb):
            vertices.extend((x, y, z) for y, z in profile)
        side = len(profile)
        faces.append(tuple(base + n for n in reversed(range(side))))
        faces.append(tuple(base + side + n for n in range(side)))
        for n in range(side):
            k = (n + 1) % side
            faces.append((base + n, base + k, base + side + k, base + side + n))
        materials.extend([material] * (side + 2))

    def rail(xa, xb, ya, yb, za, zb, material):
        section(xa, xb, [(ya, za), (yb, za), (yb, zb), (ya, zb)], material)

    # Roll-formed galvanised blades. The small flat on each ridge catches the sun.
    for leaf in range(2):
        left = -1.82 + 1.82 * leaf
        for blade in range(10):
            x = left + 0.052 + blade * 0.172
            width = 0.172
            corrugation = [(0, 0.042), (0.12, 0.018), (0.20, 0.010), (0.80, 0.010), (0.90, 0.035), (1, 0.042)]
            for (u, y), (v, next_y) in zip(corrugation, corrugation[1:]):
                base = len(vertices)
                vertices.extend(((x + u * width, y, 0.10), (x + v * width, next_y, 0.10),
                                 (x + v * width, next_y, 1.64), (x + u * width, y, 1.64)))
                faces.append(tuple(range(base, base + 4)))
                materials.append("Chapa_dobrada")
        for x in (left + 0.023, left + 1.82 - 0.023):
            rail(x - 0.023, x + 0.023, -0.006, 0.069, 0.055, 2.04, "Aco_grafite")
        for z in (0.08, 1.64, 2.02):
            rail(left, left + 1.819, -0.010, 0.075, z - 0.025, z + 0.025, "Aco_grafite")
        for blade in range(4):
            z = 1.688 + blade * 0.083
            section(left + 0.044, left + 1.775, [(-0.019, z), (0.049, z + 0.041),
                    (0.048, z + 0.057), (-0.019, z + 0.015)], "Chapa_dobrada")
    rail(-0.14, -0.115, -0.067, -0.009, 0.86, 1.05, "Zinco")
    rail(-1.85, 1.85, -0.035, 0.09, 0.01, 0.029, "Zinco")

    mesh = bpy.data.meshes.new("PortaoDeChapa")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.clear()
    for material in slots.values():
        mesh.materials.append(material)
    for poly, name in zip(mesh.polygons, materials):
        poly.material_index = list(slots).index(name)
    mesh.update()
    obj = bpy.data.objects.new("PortaoDeChapa", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    # Set distinct glTF material names and retain them when importing by surface.
    for name, color in zip(slots, ((0.073, 0.082, 0.071), (0.166, 0.165, 0.140), (0.353, 0.345, 0.313))):
        slots[name].diffuse_color = (*color, 1)
        slots[name].roughness = 0.67
    output = Path(__file__).resolve().parents[2] / "assets/models/arquitetura/portao-de-chapa.glb"
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", use_selection=True,
                              export_animations=False, export_cameras=False, export_lights=False)


if __name__ == "__main__":
    build_gate()

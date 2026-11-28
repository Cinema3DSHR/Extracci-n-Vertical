"""Baja las texturas de un GLB a un tamaño máximo (por defecto 1024) y lo vuelve a exportar.
Uso: blender -b -P tools/anatomy_v2/bajar_texturas.py -- <entrada.glb> <salida.glb> [tamaño]
"""
import bpy
import sys

args = sys.argv[sys.argv.index("--") + 1:]
src, dst = args[0], args[1]
size = int(args[2]) if len(args) > 2 else 1024
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for im in bpy.data.images:
    if im.size[0] > size:
        im.scale(size, size)
        print("TEX", im.name, "->", size)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=88)

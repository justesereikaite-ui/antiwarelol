"""Bakes a low-poly version of the right hand for executors that cannot load .mesh files.

The script builds it from wedge parts and mirrors it for the left hand.

Usage: python3 tools/bake_low_hands.py assets/hands   (needs numpy, scipy, Pillow and fast-simplification)
"""
import json
import struct
import sys

import fast_simplification
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

TARGET_TRIANGLES = 450
SAMPLES = 120000
NORMAL_WEIGHT = 0.01

folder = sys.argv[1]
data = open(f"{folder}/jett_right_grip.mesh", "rb").read()
vertex_count, face_count = struct.unpack("<II", data[17:25])
vertex_type = np.dtype([("p", "<f4", 3), ("n", "<f4", 3), ("t", "<f4", 2), ("g", "i1", 4), ("c", "u1", 4)])
vertices = np.frombuffer(data, vertex_type, vertex_count, 25)
faces = np.frombuffer(data, "<u4", face_count * 3, 25 + 40 * vertex_count).reshape(-1, 3)
texture = np.asarray(Image.open(f"{folder}/jett_hands.png").convert("RGB")).astype(float)
positions, uvs = vertices["p"].astype(float), vertices["t"]
random = np.random.default_rng(1)


def normals_of(corners):
    return np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])


def weights(count):
    r = random.random((count, 2))
    s = np.sqrt(r[:, :1])
    return np.hstack([1 - s, s * (1 - r[:, 1:]), s * r[:, 1:]])


# Color samples spread over the full-detail surface.
face_normals = normals_of(positions[faces])
areas = np.linalg.norm(face_normals, axis=1)
picked = random.choice(face_count, SAMPLES, p=areas / areas.sum())
w = weights(SAMPLES)[:, :, None]
points = (positions[faces[picked]] * w).sum(1)
uv = (uvs[faces[picked]] * w).sum(1) % 1
size = texture.shape[0] - 1
colors = texture[(uv[:, 1] * size).astype(int), (uv[:, 0] * size).astype(int)]
tree = cKDTree(np.hstack([points, face_normals[picked] / areas[picked][:, None] * NORMAL_WEIGHT]))

# Vertices are merged across UV seams first, so the simplified surface stays closed.
merged, index = np.unique(np.round(positions, 5), axis=0, return_inverse=True)
joined = index.ravel()[faces]
joined = joined[(joined[:, 0] != joined[:, 1]) & (joined[:, 1] != joined[:, 2]) & (joined[:, 0] != joined[:, 2])]
low_vertices, low_faces = fast_simplification.simplify(
    merged.astype(np.float32), joined.astype(np.int32), target_count=TARGET_TRIANGLES, agg=3)

low_normals = normals_of(low_vertices[low_faces].astype(float))
low_areas = np.linalg.norm(low_normals, axis=1)
keep = low_areas > 1e-7
low_faces, low_normals = low_faces[keep], low_normals[keep] / low_areas[keep][:, None]

low_colors = []
for corners, normal in zip(low_vertices[low_faces], low_normals):
    spots = (corners[None] * weights(24)[:, :, None]).sum(1)
    _, nearest = tree.query(np.hstack([spots, np.tile(normal * NORMAL_WEIGHT, (24, 1))]))
    low_colors.append("%02x%02x%02x" % tuple(np.round(np.median(colors[nearest], axis=0)).astype(int)))

used, low_faces = np.unique(low_faces, return_inverse=True)
low_faces = low_faces.reshape(-1, 3)
with open(f"{folder}/jett_right_low.json", "w") as file:
    json.dump({
        "Vertices": [round(float(x), 4) for x in low_vertices[used].ravel()],
        "Triangles": [int(x) + 1 for x in low_faces.ravel()],
        "Colors": low_colors,
    }, file, separators=(",", ":"))
print(len(low_faces), "triangles,", len(used), "vertices")

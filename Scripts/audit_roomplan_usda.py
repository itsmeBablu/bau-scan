#!/usr/bin/env python3
"""Limited read-only audit of supplied Apple's ASCII parametric USDZ assets.

NOT a general USD parser: no composition, variants, inheritance or arbitrary
transform evaluation. Recognises the inspected cube-wall / planar-floor layout
only and reports element-local comparisons, never certified world geometry.
Use OpenUSD independently for authoritative composition/schema validation.
"""
import argparse
import ast
import hashlib
import io
import json
import math
from pathlib import Path
import re
import zipfile
from audit_scan_exports import area


def attribute(text, declaration):
    values = re.findall(r"^\s*"+re.escape(declaration)+r" = ([^\r\n]+)$", text, re.MULTILINE)
    if len(values) != 1 or len(values[0]) > 16*1024*1024:
        raise ValueError(f"Unsupported or ambiguous USDA attribute: {declaration}")
    result = ast.literal_eval(values[0])
    return result


def number(value):
    return isinstance(value, (int, float)) and math.isfinite(value) and abs(value) < 1e9


def matrix(text):
    value = attribute(text, "matrix4d xformOp:transform")
    if len(value) != 4 or any(len(row) != 4 or not all(number(v) for v in row) for row in value):
        raise ValueError("Invalid matrix")
    return value


def inner_text(archive, name):
    info = archive.getinfo(name)
    if info.file_size > 32*1024*1024:
        raise ValueError("Oversized USDA asset")
    text = archive.read(name).decode("utf-8-sig")
    if not text.startswith("#usda 1.0"):
        raise ValueError("ASCII USDA required; binary USD is not parsed")
    return text


def inspect(filename):
    with zipfile.ZipFile(filename) as outer:
        names = outer.namelist()
        usd = [name for name in names if name.endswith(".usdz")]
        data_files = [name for name in names if "/Data/" in name and name.endswith(".json") and not name.endswith("/resolved-geometry.json")]
        if len(usd) != 1 or len(data_files) != 1 or len(set(names)) != len(names):
            raise ValueError("Expected unique USDZ and neutral geometry JSON")
        if outer.getinfo(usd[0]).file_size > 128*1024*1024 or outer.getinfo(data_files[0]).file_size > 32*1024*1024:
            raise ValueError("Outer entry budget exceeded")
        model = json.loads(outer.read(data_files[0]))
        rooms = [r for s in model["stories"] for r in s["rooms"]] if "stories" in model else [model]
        walls = {}
        for room in rooms:
            for wall in room["walls"]:
                # Preserve multiple room-side observations of a shared UUID.
                walls.setdefault(wall["id"], []).append(wall)
        usdz_bytes = outer.read(usd[0])
        with zipfile.ZipFile(io.BytesIO(usdz_bytes)) as inner:
            entries = inner.infolist()
            if len(entries) > 10000 or len({e.filename for e in entries}) != len(entries) or sum(e.file_size for e in entries) > 256*1024*1024:
                raise ValueError("Nested archive budget or identity failure")
            result = {"archive": filename.name, "sourceUSDZSHA256": hashlib.sha256(usdz_bytes).hexdigest(),
                      "inspectionScope": "limited authored asset-local USDA inspection; no USD composition evaluated",
                      "jsonRoomCount": len(rooms), "jsonRoomPolygonAreaSumM2": sum(area(r["floorPolygon"]) for r in rooms),
                      "appleFloorAssets": [], "cubeWallComparisons": [], "unsupportedWallAssets": [],
                      "accuracyMm": None, "deviceValidationPending": True}
            for entry in entries:
                name = entry.filename
                if re.fullmatch(r"assets/Parametric/Walls/Wall\d+/Wall\d+\.usda", name):
                    text = inner_text(inner, name)
                    if len(re.findall(r'\bdef Cube "', text)) != 1 or len(re.findall(r"matrix4d xformOp:transform", text)) != 1:
                        result["unsupportedWallAssets"].append(name)
                        continue
                    ids = re.findall(r'string UUID = "([0-9A-Fa-f-]+)"', text)
                    if len(ids) != 1:
                        raise ValueError("Missing/ambiguous wall UUID")
                    scale = attribute(text, "double3 xformOp:scale")
                    if len(scale) != 3 or not all(number(v) and v > 0 for v in scale):
                        raise ValueError("Invalid wall scale")
                    if attribute(text, "double size") != 1:
                        raise ValueError("Unsupported non-unit cube")
                    m = matrix(text)
                    ends = [{"x": m[3][0]+sign*scale[0]*m[0][0]/2, "y": -(m[3][2]+sign*scale[0]*m[0][2]/2)} for sign in (-1, 1)]
                    comparisons = []
                    for wall in walls.get(ids[0], []):
                        a, b = wall["segment"]["start"], wall["segment"]["end"]
                        def d(p, q):
                            return math.hypot(p["x"]-q["x"], p["y"]-q["y"])
                        comparisons.append(min(max(d(ends[0], a), d(ends[1], b)), max(d(ends[0], b), d(ends[1], a))))
                    result["cubeWallComparisons"].append({"wallID": ids[0], "asset": name,
                        "minimumJSONEndpointDifferenceM": min(comparisons) if comparisons else None})
                if re.fullmatch(r"assets/Parametric/Floors/Floor\d+\.usda", name):
                    text = inner_text(inner, name)
                    points = attribute(text, "point3f[] points")
                    counts = attribute(text, "int[] faceVertexCounts")
                    indices = attribute(text, "int[] faceVertexIndices")
                    if len(points) > 250000 or len(indices) > 600000 or any(count != 3 for count in counts) or len(indices) != len(counts)*3:
                        raise ValueError("Unsupported floor topology")
                    if any(len(p) != 3 or not all(number(v) for v in p) for p in points) or any(type(i) is not int or i < 0 or i >= len(points) for i in indices):
                        raise ValueError("Invalid floor points/indices")
                    # Supplied RoomPlan floors use local XY with top at z=0.
                    # Deliberately do not infer alternate asset orientations.
                    triangles = [indices[i:i+3] for i in range(0, len(indices), 3)]
                    top = [triangle for triangle in triangles if all(abs(points[i][2]) < 1e-8 for i in triangle)]
                    if not top:
                        raise ValueError("No recognised local z=0 floor top")
                    top_area = 0
                    for triangle in top:
                        a, b, c = [points[i] for i in triangle]
                        top_area += abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))/2
                    result["appleFloorAssets"].append({"asset": name, "localTopTriangleCount": len(top),
                        "authoredTopTriangleAreaSumM2": top_area, "assetTransform": matrix(text)})
            return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    args = parser.parse_args()
    print(json.dumps([inspect(path) for path in args.archives], ensure_ascii=False, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Inspect native USD with an existing OpenUSD Python environment. No install.

Usage: python3 Scripts/inspect_project_usd.py scene.usdc accepted-layout.json --expected expected.json
Run usdchecker separately; this tool does not certify material conformance.
"""
import argparse
import json
import math
from pathlib import Path


def polygon_area(points):
    if len(points) < 3 or any(len(p) != 3 or not all(math.isfinite(v) for v in p) for p in points):
        raise ValueError("Invalid polygon points")
    normal = [0.0, 0.0, 0.0]
    for a, b in zip(points, points[1:]+points[:1]):
        normal[0] += a[1]*b[2]-a[2]*b[1]
        normal[1] += a[2]*b[0]-a[0]*b[2]
        normal[2] += a[0]*b[1]-a[1]*b[0]
    return math.sqrt(sum(v*v for v in normal))/2


def triangle_metrics(points, counts, indices):
    if not counts or any(n != 3 for n in counts) or len(indices) != 3*len(counts):
        raise ValueError("Invalid triangle topology")
    if any(not isinstance(i, int) or isinstance(i, bool) for i in indices) or set(indices) != set(range(len(points))):
        raise ValueError("Unused vertices or invalid indices")
    area = sum(polygon_area([points[indices[i+j]] for j in range(3)]) for i in range(0, len(indices), 3))
    return len(counts), area


def curve_edges(points, counts, periodic=False):
    if not counts or any(not isinstance(n, int) or n < 2 for n in counts) or sum(counts) != len(points):
        raise ValueError("Invalid curve vertex counts")
    if any(len(p) != 3 or not all(math.isfinite(v) for v in p) for p in points):
        raise ValueError("Invalid curve points")
    edges, offset = [], 0
    for count in counts:
        segment = points[offset:offset+count]
        edges.extend(zip(segment, segment[1:]))
        if periodic:
            edges.append((segment[-1], segment[0]))
        offset += count
    return edges


def check_edges(actual, expected, tolerance=0.0001):
    if len(actual) != len(expected):
        raise ValueError("Opening edge count differs")
    remaining = list(expected)
    def close(a, b):
        return math.dist(a, b) <= tolerance
    for a, b in actual:
        matches = [i for i, (c, d) in enumerate(remaining) if (close(a, c) and close(b, d)) or (close(a, d) and close(b, c))]
        if len(matches) != 1:
            raise ValueError("Opening edges differ from accepted corners")
        remaining.pop(matches[0])


def check_bounds(points, record):
    if not points or any(len(p) != 3 or not all(math.isfinite(v) for v in p) for p in points):
        raise ValueError("Missing/nonfinite world points")
    for key, operation in (("min", min), ("max", max)):
        if key not in record:
            continue
        actual = [operation(p[a] for p in points) for a in range(3)]
        if len(record[key]) != 3 or any(not math.isfinite(b) or abs(a-b) > 0.0001 for a, b in zip(actual, record[key])):
            raise ValueError(f"World {key} bounds / elevation differ: {actual}")


def inspect(scene_file, revision_file, expected_file):
    from pxr import Usd, UsdGeom, Gf
    stage = Usd.Stage.Open(str(scene_file))
    if not stage:
        raise ValueError("OpenUSD could not open the scene")
    if UsdGeom.GetStageUpAxis(stage) != UsdGeom.Tokens.y:
        raise ValueError("Expected Y-up")
    if not stage.HasAuthoredMetadata("metersPerUnit") or UsdGeom.GetStageMetersPerUnit(stage) != 1:
        raise ValueError("Expected explicitly authored metre units")
    revision = json.loads(revision_file.read_text(encoding="utf-8-sig"))
    records = []
    seen = set()
    expected_records = json.loads(expected_file.read_text(encoding="utf-8-sig"))
    expected = {(r["floor"], r["room"], r["element"]): r for r in expected_records}
    if len(expected) != len(expected_records):
        raise ValueError("Duplicate expected element identities")
    checked = set()
    transforms = UsdGeom.XformCache()

    def check_element(element, record, identity):
        world_points, edges = [], []
        triangles, segments, area = 0, 0, 0.0
        geometry = [p for p in Usd.PrimRange(element) if p.IsA(UsdGeom.Gprim)]
        if not geometry:
            raise ValueError(f"Empty element {identity}")
        for prim in geometry:
            path = str(prim.GetPath())
            if path in seen:
                raise ValueError(f"Geometry included twice: {path}")
            seen.add(path)
            if prim.IsA(UsdGeom.Mesh):
                mesh = UsdGeom.Mesh(prim)
                points = mesh.GetPointsAttr().Get() or []
                matrix = transforms.GetLocalToWorldTransform(prim)
                points = [matrix.Transform(Gf.Vec3d(*p)) for p in points]
                counts = list(mesh.GetFaceVertexCountsAttr().Get() or [])
                indices = list(mesh.GetFaceVertexIndicesAttr().Get() or [])
                n, value = triangle_metrics(points, counts, indices)
                triangles += n
                area += value
            elif prim.IsA(UsdGeom.BasisCurves):
                curves = UsdGeom.BasisCurves(prim)
                if curves.GetTypeAttr().Get() != UsdGeom.Tokens.linear:
                    raise ValueError(f"Expected linear opening outline: {path}")
                points = curves.GetPointsAttr().Get() or []
                matrix = transforms.GetLocalToWorldTransform(prim)
                points = [matrix.Transform(Gf.Vec3d(*p)) for p in points]
                counts = list(curves.GetCurveVertexCountsAttr().Get() or [])
                edges += curve_edges(points, counts, curves.GetWrapAttr().Get() == UsdGeom.Tokens.periodic)
                segments = len(edges)
            else:
                raise ValueError(f"Unsupported native geometry; reader acceptance pending: {path}")
            world_points += points
        check_bounds(world_points, record)
        if "segments" in record:
            if triangles or segments != record["segments"]:
                raise ValueError(f"Opening outline segment count differs: {identity}")
            check_edges(edges, record["edges"])
        else:
            if segments or not triangles or ("triangles" in record and triangles != record["triangles"]):
                raise ValueError(f"Triangle count differs: {identity}")
            if "area" in record and abs(area-record["area"]) > 0.0001:
                raise ValueError(f"Envelope net surface area differs: {identity}: {area}")
        return triangles

    for floor in revision["floors"]:
        name = "floor_" + floor["id"].replace("-", "_")
        roots = [p for p in stage.Traverse() if p.GetName() == name]
        if len(roots) != 1:
            raise ValueError(f"Expected exactly one floor {name}")
        root = roots[0]
        alternatives = set(floor.get("alternativeRoomIDs") or [])
        for story in floor["house"]["stories"]:
            for room in story["rooms"]:
                if room["id"] in alternatives:
                    continue
                room_name = "room_" + room["id"].replace("-", "_")
                containers = [p for p in root.GetChildren() if p.GetName() == room_name]
                if len(containers) != 1:
                    raise ValueError(f"Missing unique room container {room_name}")
                elements = list(containers[0].GetChildren())
                names = [p.GetName() for p in elements]
                if not elements or len(names) != len(set(names)):
                    raise ValueError(f"Empty room or duplicate element identities: {room_name}")
                triangles = 0
                for element in elements:
                    identity = (name, room_name, element.GetName())
                    if identity not in expected or identity in checked:
                        raise ValueError(f"Unexpected or duplicate element: {identity}")
                    checked.add(identity)
                    triangles += check_element(element, expected[identity], identity)
                records.append({"floorID": floor["id"], "roomID": room["id"],
                                "elements": len(elements), "triangles": triangles})
        envelope = floor.get("envelope")
        if envelope:
            containers = [p for p in root.GetChildren() if p.GetName() == "interior_envelope"]
            if len(containers) != 1:
                raise ValueError("Missing unique interior envelope")
            actual = {p.GetName(): p for p in containers[0].GetChildren()}
            if len(actual) != len(list(containers[0].GetChildren())):
                raise ValueError("Duplicate envelope element names")
            elevation = floor.get("elevation") or 0
            def world(points):
                return [(p["x"], p["y"]+elevation, p["z"]) for p in points]
            openings = [w for w in floor.get("inclinedOpenings") or [] if w["confirmed"]]
            required = set()
            for face in envelope["faces"]:
                element_name = "face_" + face["id"].replace("-", "_")
                required.add(element_name)
                points = world(face["vertices"])
                holes = [w for w in openings if w["hostFaceID"] == face["id"]]
                area = polygon_area(points)-sum(polygon_area(world(w["corners"])) for w in holes)
                # Bounds may shrink if a confirmed cut touches the entire face
                # edge; those cases need an explicit expected bounds fixture.
                record = {"area": area}
                identity = (name, "interior_envelope", element_name)
                record.update(expected.get(identity, {}))
                if holes and ("min" not in record or "max" not in record):
                    raise ValueError(f"Cut envelope face needs explicit expected world bounds: {identity}")
                if not holes:
                    record.setdefault("min", [min(p[a] for p in points) for a in range(3)])
                    record.setdefault("max", [max(p[a] for p in points) for a in range(3)])
                if element_name not in actual:
                    raise ValueError(f"Missing envelope face: {identity}")
                check_element(actual[element_name], record, identity)
                if identity in expected:
                    checked.add(identity)
            for opening in openings:
                element_name = "roof_window_" + opening["id"].replace("-", "_")
                required.add(element_name)
                points = world(opening["corners"])
                record = {"segments": 4, "edges": [(points[i], points[(i+1)%4]) for i in range(4)],
                          "min": [min(p[a] for p in points) for a in range(3)],
                          "max": [max(p[a] for p in points) for a in range(3)]}
                if element_name not in actual:
                    raise ValueError(f"Missing confirmed window outline: {element_name}")
                identity = (name, "interior_envelope", element_name)
                check_element(actual[element_name], record, identity)
                if identity in expected:
                    checked.add(identity)
            if set(actual) != required:
                raise ValueError("Unexpected or unconfirmed envelope/window geometry")
    if checked != set(expected):
        raise ValueError(f"Missing elements: {sorted(set(expected)-checked)}")
    all_geometry = {str(p.GetPath()) for p in stage.Traverse() if p.IsA(UsdGeom.Gprim)}
    if seen != all_geometry:
        raise ValueError("Unexpected geometry exists outside the checked hierarchy")
    return {"units": "metres", "upAxis": "Y", "rooms": records,
            "materialConformance": "not checked; run usdchecker"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scene", type=Path)
    parser.add_argument("revision", type=Path)
    parser.add_argument("--expected", type=Path, required=True)
    args = parser.parse_args()
    try:
        print(json.dumps(inspect(args.scene, args.revision, args.expected), indent=2))
    except (ImportError, ValueError, OSError) as error:
        parser.exit(1, f"USD inspection unavailable or failed: {error}\n")


if __name__ == "__main__":
    main()

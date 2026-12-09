#!/usr/bin/env python3
"""Read-only export ZIP audit. No extraction, package rewrite or accuracy claim.

This inspects exported JSON, not Apple's raw RoomPlan observations. Distances
screen wall-boundary support only. Building floor heights cannot be compared
between independently captured coordinate frames without registration.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import zipfile


def distance(point, start, end):
    dx, dy = end["x"]-start["x"], end["y"]-start["y"]
    square = dx*dx+dy*dy
    t = max(0, min(1, ((point["x"]-start["x"])*dx+(point["y"]-start["y"])*dy)/square)) if square else 0
    return math.hypot(point["x"]-start["x"]-t*dx, point["y"]-start["y"]-t*dy)


def area(points):
    if len(points) < 3:
        return 0
    return abs(sum(a["x"]*b["y"]-b["x"]*a["y"] for a, b in zip(points, points[1:]+points[:1])))/2


def audit(filename):
    with zipfile.ZipFile(filename) as archive:
        files = [entry for entry in archive.infolist() if not entry.is_dir()]
        if len(files) > 10000 or sum(entry.file_size for entry in files) > 512*1024*1024:
            raise ValueError("Archive exceeds audit budget")
        names = [entry.filename for entry in files]
        if len(set(names)) != len(names):
            raise ValueError("Duplicate archive entry")
        candidates = [entry for entry in files if "/Data/" in entry.filename and entry.filename.endswith(".json") and not entry.filename.endswith("/resolved-geometry.json")]
        if len(candidates) != 1 or candidates[0].file_size > 32*1024*1024:
            raise ValueError("Expected one bounded exported House/FloorPlan JSON")
        data = archive.read(candidates[0])
        value = json.loads(data)
        stories = value.get("stories", [{"index": value.get("story"), "rooms": [value]}])
        result = {"archive": filename.name, "exportedJSON": candidates[0].filename,
                  "jsonSHA256": hashlib.sha256(data).hexdigest(),
                  "originalRoomPlanDataPresent": any(Path(name).name in ("room.json", "scan.json", "structure.json", "structure-apple.json") for name in names),
                  "floorDatumScope": "capture-local; no inter-capture registration supplied",
                  "deviceValidationPending": True, "accuracyMm": None, "stories": []}
        for story in stories:
            output = {"index": story["index"], "captureLocalElevationM": story.get("floorElevation"), "rooms": []}
            for room in story["rooms"]:
                polygon = room["floorPolygon"]
                walls = {wall["id"]: wall for wall in room["walls"]}
                unsupported = []
                if room.get("floorOutlineSource") == "wallBoundary":
                    for index, (a, b) in enumerate(zip(polygon, polygon[1:]+polygon[:1])):
                        if math.hypot(b["x"]-a["x"], b["y"]-a["y"]) < 0.1:
                            continue
                        midpoint = {"x": (a["x"]+b["x"])/2, "y": (a["y"]+b["y"])/2}
                        nearest = min((distance(midpoint, wall["segment"]["start"], wall["segment"]["end"]) for wall in walls.values()), default=math.inf)
                        if nearest > 0.26:
                            unsupported.append({"edge": index+1, "midpointToNearestRoomWallM": nearest if math.isfinite(nearest) else None})
                offsets = []
                for opening in room["openings"]:
                    host = walls.get(opening.get("wallID"))
                    offset = distance(opening["center"], host["segment"]["start"], host["segment"]["end"]) if host else None
                    if offset is None or offset > 0.05:
                        offsets.append({"openingID": opening["id"], "centerToHostM": offset})
                output["rooms"].append({"id": room["id"], "name": room["name"],
                    "polygonAreaM2": area(polygon), "ceilingHeightRangeM": room["ceilingHeight"],
                    "floorOutlineSource": room.get("floorOutlineSource"), "wallCount": len(walls),
                    "openingCount": len(room["openings"]), "unsupportedBoundaryEdges": unsupported,
                    "openingHostWarnings": offsets})
            result["stories"].append(output)
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    args = parser.parse_args()
    print(json.dumps([audit(path) for path in args.archives], ensure_ascii=False, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()

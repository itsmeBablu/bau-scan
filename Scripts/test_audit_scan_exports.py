import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from audit_scan_exports import audit, area, distance


class ExportAuditTests(unittest.TestCase):
    def test_distance_is_to_segment_and_area_does_not_depend_on_winding(self):
        a, b = {"x": 0, "y": 0}, {"x": 1, "y": 0}
        self.assertEqual(distance({"x": 2, "y": 0}, a, b), 1)
        polygon = [a, b, {"x": 1, "y": 1}, {"x": 0, "y": 1}]
        self.assertEqual(area(polygon), 1)
        self.assertEqual(area(list(reversed(polygon))), 1)

    def test_missing_wall_support_is_warning_without_rewriting_source(self):
        room = {"id": "room", "name": "Room", "story": 0, "floorOutlineSource": "wallBoundary",
                "floorPolygon": [{"x": 0, "y": 0}, {"x": 2, "y": 0}, {"x": 2, "y": 2}, {"x": 0, "y": 2}],
                "walls": [], "openings": [], "ceilingHeight": [2, 3]}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"scan.zip"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("Room/Data/Room.json", json.dumps(room))
            before = path.read_bytes()
            result = audit(path)
            self.assertEqual(len(result["stories"][0]["rooms"][0]["unsupportedBoundaryEdges"]), 4)
            self.assertIsNone(result["accuracyMm"])
            self.assertFalse(result["originalRoomPlanDataPresent"])
            self.assertEqual(path.read_bytes(), before)
            room["floorOutlineSource"] = "capturedSurface"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("Room/Data/Room.json", json.dumps(room))
            self.assertEqual(audit(path)["stories"][0]["rooms"][0]["unsupportedBoundaryEdges"], [])

    def test_ambiguous_json_selection_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/"scan.zip"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("A/Data/A.json", "{}")
                archive.writestr("B/Data/B.json", "{}")
            with self.assertRaises(ValueError):
                audit(path)


if __name__ == "__main__":
    unittest.main()

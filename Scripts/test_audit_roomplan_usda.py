import io
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from audit_roomplan_usda import inspect, attribute


class USDAAuditTests(unittest.TestCase):
    def test_only_one_literal_attribute_is_accepted(self):
        self.assertEqual(attribute("double size = 1\n", "double size"), 1)
        with self.assertRaises(ValueError):
            attribute("double size = 1\ndouble size = 2", "double size")
        with self.assertRaises((ValueError, SyntaxError)):
            attribute("double size = __import__('os').getcwd()", "double size")

    def test_floor_and_cube_comparison_are_read_only_and_keep_scope_explicit(self):
        wall = {"id": "00000000-0000-0000-0000-000000000001", "segment": {"start": {"x": -1, "y": 0}, "end": {"x": 1, "y": 0}}}
        room = {"id": "r", "name": "Room", "walls": [wall], "floorPolygon": [{"x": 0, "y": 0}, {"x": 2, "y": 0}, {"x": 2, "y": 2}, {"x": 0, "y": 2}]}
        floor = '''#usda 1.0
point3f[] points = [(0, 0, 0), (2, 0, 0), (2, 2, 0), (0, 2, 0)]
int[] faceVertexCounts = [3, 3]
int[] faceVertexIndices = [0, 1, 2, 0, 2, 3]
matrix4d xformOp:transform = ((1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1))
'''
        cube = '''#usda 1.0
string UUID = "00000000-0000-0000-0000-000000000001"
def Cube "Wall0" {}
double size = 1
double3 xformOp:scale = (2, 3, 0.0001)
matrix4d xformOp:transform = ((1,0,0,0),(0,1,0,0),(0,0,1,0),(0,1.5,0,1))
'''
        inner = io.BytesIO()
        with zipfile.ZipFile(inner, "w") as archive:
            archive.writestr("assets/Parametric/Floors/Floor0.usda", floor)
            archive.writestr("assets/Parametric/Walls/Wall0/Wall0.usda", cube)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)/"room.zip"
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("Room/Data/Room.json", json.dumps(room))
                archive.writestr("Room/Models/Room.usdz", inner.getvalue())
            before = path.read_bytes()
            result = inspect(path)
            self.assertEqual(result["appleFloorAssets"][0]["authoredTopTriangleAreaSumM2"], 4)
            self.assertEqual(result["cubeWallComparisons"][0]["minimumJSONEndpointDifferenceM"], 0)
            self.assertIsNone(result["accuracyMm"])
            self.assertIn("no USD composition evaluated", result["inspectionScope"])
            self.assertEqual(path.read_bytes(), before)


if __name__ == "__main__":
    unittest.main()

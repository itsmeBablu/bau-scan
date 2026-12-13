import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

try:
    from pxr import Usd, UsdGeom, UsdShade
except ImportError as error:
    raise unittest.SkipTest("Run with an existing OpenUSD reader environment") from error

from check_project_usd_schema import inspect


class ProjectUSDSchemaTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.path = Path(self.folder.name)/"scene.usdc"

    def stage(self, metres=True):
        stage = Usd.Stage.CreateNew(str(self.path))
        cube = UsdGeom.Cube.Define(stage, "/Building")
        stage.SetDefaultPrim(cube.GetPrim())
        UsdGeom.SetStageUpAxis(stage, "Y")
        if metres:
            UsdGeom.SetStageMetersPerUnit(stage, 1)
        return stage, cube.GetPrim()

    def testAuthoredMetreYUpScenePassesAvailableValidators(self):
        stage, _ = self.stage()
        stage.GetRootLayer().Save()
        report = inspect(self.path)
        self.assertEqual(report["status"], "passed", report)
        self.assertGreater(report["validatorCount"], 0)
        self.assertEqual(report["counts"]["error"], 0)

    def testMissingBindingAPIFailsAndExplicitSyntheticRepairIsRecognized(self):
        stage, prim = self.stage()
        material = UsdShade.Material.Define(stage, "/Material")
        prim.CreateRelationship("material:binding").SetTargets([material.GetPath()])
        stage.GetRootLayer().Save()
        report = inspect(self.path)
        self.assertEqual(report["status"], "failed")
        self.assertTrue(any("MissingMaterialBindingAPI" in item["identifier"] for item in report["diagnostics"]))
        # Only this disposable synthetic stage is modified; the checker never repairs.
        UsdShade.MaterialBindingAPI.Apply(prim)
        stage.GetRootLayer().Save()
        self.assertEqual(inspect(self.path)["status"], "passed")

    def testDefaultCentimetresCannotPassAsProjectMetres(self):
        stage, _ = self.stage(metres=False)
        stage.GetRootLayer().Save()
        report = inspect(self.path)
        self.assertEqual(report["status"], "failed")
        self.assertTrue(any("metersPerUnit" in message for message in report["projectRequirementErrors"]))

    def testNonfiniteMetresCannotPassProjectRequirements(self):
        stage, _ = self.stage()
        stage.SetMetadata("metersPerUnit", float("nan"))
        stage.GetRootLayer().Save()
        report = inspect(self.path)
        self.assertEqual(report["status"], "failed")
        self.assertTrue(report["projectRequirementErrors"])

    def testCLIRejectsUnreadableFileAndCannotOverwriteSource(self):
        self.path.write_bytes(b"not a USD crate")
        original = self.path.read_bytes()
        script = Path(__file__).with_name("check_project_usd_schema.py")
        result = subprocess.run([sys.executable, str(script), str(self.path)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(json.loads(result.stdout)["status"], "unavailable")
        overwrite = subprocess.run([sys.executable, str(script), str(self.path), "--output", str(self.path)], capture_output=True)
        self.assertEqual(overwrite.returncode, 2)
        self.assertEqual(self.path.read_bytes(), original)
        alias = self.path.with_name("report.json")
        os.link(self.path, alias)
        hardlink = subprocess.run([sys.executable, str(script), str(self.path), "--output", str(alias)], capture_output=True)
        self.assertEqual(hardlink.returncode, 2)
        self.assertEqual(self.path.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()

"""Numeric checker tests only; these do not run OpenUSD or read a native file."""
import math
import unittest
from inspect_project_usd import polygon_area, triangle_metrics, curve_edges, check_edges, check_bounds


class USDMetricTests(unittest.TestCase):
    def test_sloped_area_and_elevation_bounds_are_independent(self):
        points = [(0, 6, 0), (4, 6, 0), (4, 10, 4), (0, 10, 4)]
        count, area = triangle_metrics(points, [3, 3], [0, 1, 2, 0, 2, 3])
        self.assertEqual(count, 2)
        self.assertAlmostEqual(area, 16*math.sqrt(2))
        self.assertAlmostEqual(polygon_area(points), area)
        check_bounds(points, {"min": [0, 6, 0], "max": [4, 10, 4]})
        with self.assertRaises(ValueError):
            check_bounds(points, {"min": [0, 12, 0], "max": [4, 16, 4]})

    def test_compact_mesh_check_rejects_bad_indices_and_unused_vertices(self):
        points = [(0, 0, 0), (1, 0, 0), (0, 1, 0)]
        for indices in ([0, 1, -1], [0, 1, 3], [0, 1, True]):
            with self.assertRaises(ValueError):
                triangle_metrics(points, [3], indices)
        with self.assertRaises(ValueError):
            triangle_metrics(points+[(99, 99, 99)], [3], [0, 1, 2])
        with self.assertRaises(ValueError):
            triangle_metrics(points, [4], [0, 1, 2])

    def test_window_outline_checks_edges_not_just_bounds_or_count(self):
        points = [(1, 7, 1), (2, 7, 1), (2, 8, 2), (1, 8, 2)]
        expected = curve_edges(points, [4], periodic=True)
        closed = curve_edges(points+[points[0]], [5])
        check_edges(closed, expected)
        reversed_edges = [(b, a) for a, b in reversed(expected)]
        check_edges(reversed_edges, expected)
        crossed = curve_edges([points[i] for i in [0, 2, 1, 3]], [4], periodic=True)
        with self.assertRaises(ValueError):
            check_edges(crossed, expected)
        with self.assertRaises(ValueError):
            curve_edges(points, [5])

    def test_nonfinite_data_is_rejected(self):
        with self.assertRaises(ValueError):
            check_bounds([(0, math.nan, 0)], {})
        with self.assertRaises(ValueError):
            polygon_area([(0, 0, 0), (1, 0, 0), (0, 1, math.inf)])


class WindowPaneTests(unittest.TestCase):
    def test_pane_boundary_excludes_only_shared_diagonal(self):
        from inspect_project_usd import pane_edges
        points = [(1, 7, 1), (2, 7, 1), (2, 8, 2), (1, 8, 2)]
        check_edges(pane_edges(points, [3, 3], [0, 1, 2, 0, 2, 3]),
                    [(points[i], points[(i+1)%4]) for i in range(4)])
        for indices in ([0, 1, 2, 0, 1, 2], [0, 1, 2, 0, 1, 3]):
            if indices == [0, 1, 2, 0, 1, 3]:
                # This shares a boundary edge, so its exterior differs.
                with self.assertRaises(ValueError):
                    check_edges(pane_edges(points, [3, 3], indices),
                                [(points[i], points[(i+1)%4]) for i in range(4)])
            else:
                with self.assertRaises(ValueError):
                    pane_edges(points, [3, 3], indices)

class PolygonPaneTests(unittest.TestCase):
    def test_pentagon_keeps_five_observed_edges(self):
        from inspect_project_usd import pane_edges
        points = [(0, 0, 0), (2, 0, 0), (2, 2, 0), (1, 3, 0), (0, 2, 0)]
        check_edges(pane_edges(points, [3, 3, 3], [0, 1, 2, 0, 2, 3, 0, 3, 4]),
                    [(points[i], points[(i+1)%5]) for i in range(5)])
        with self.assertRaises(ValueError):
            pane_edges(points, [3, 3], [0, 1, 2, 0, 2, 3])

if __name__ == "__main__":
    unittest.main()

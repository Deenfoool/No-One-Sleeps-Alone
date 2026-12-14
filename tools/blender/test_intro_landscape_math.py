"""Pure-Python invariants for the Blender landscape contract."""
import math
import unittest
import intro_landscape_math as lm

class LandscapeTests(unittest.TestCase):
    def test_map_area_and_house_pad(self):
        self.assertEqual(lm.WIDTH*lm.DEPTH/(220*280),4)
        for x in [100,104,114,124,128]:
            for y in [6,15,20,26]:self.assertAlmostEqual(lm.ground(x,y),0)

    def test_road_width_grade_and_bounds(self):
        for y in range(-262,294,2):
            a,b=lm.road_point(y,-3.6),lm.road_point(y,3.6)
            self.assertAlmostEqual(math.dist(a,b),7.2,places=7)
            self.assertLess(abs((lm.road_z(y+.1)-lm.road_z(y-.1))/.2),.02)
            for p in [a,b]:
                self.assertTrue(-175<=p[0]<=265 and -265<=p[1]<=295)
            self.assertAlmostEqual(lm.ground(lm.road_x(y),y),lm.road_z(y),places=7)

    def test_curve_is_continuous_and_not_straight(self):
        xs=[lm.road_x(y) for y in range(-260,294)]
        self.assertGreater(max(xs)-min(xs),50)
        for y in range(-260,294):
            curvature=abs((lm.road_slope(y+.1)-lm.road_slope(y-.1))/.2)/(1+lm.road_slope(y)**2)**1.5
            self.assertLess(curvature,.08)
            self.assertLess(abs(lm.road_x(y+.01)-lm.road_x(y-.01)),.04)

    def test_tree_clearance_and_relief(self):
        for y in range(-250,290,5):self.assertTrue(lm.excluded_tree(lm.road_x(y),y))
        for x in range(10,102,4):self.assertTrue(lm.excluded_tree(x,9))
        heights=[lm.ground(x,y) for x in range(-175,266,10) for y in range(-265,296,10)]
        self.assertTrue(all(math.isfinite(v) for v in heights))
        self.assertGreater(max(heights)-min(heights),12)

if __name__=='__main__':unittest.main()

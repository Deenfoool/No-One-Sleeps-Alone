import math
import unittest
import intro_crash_math as cm

class CrashMathTests(unittest.TestCase):
    def test_event_order_and_no_premature_damage(self):
        self.assertLess(cm.IMPACT,cm.TRIP)
        self.assertLess(cm.TRIP,cm.SIDE_HIT)
        self.assertLess(cm.SIDE_HIT,cm.SETTLED)
        self.assertEqual(cm.roll(cm.IMPACT),0)
        self.assertEqual(cm.roll(3300),math.pi/2)

    def test_front_compression_is_local(self):
        rear=(.2,-2.5,1.3)
        self.assertEqual(cm.front_damage(rear),rear)
        p=(-.55,3.5,1.2);damaged=cm.front_damage(p)
        self.assertGreater(p[1]-damaged[1],.6)
        self.assertLess(p[1]-damaged[1],.9)
        self.assertLess(abs(p[0]-damaged[0]),.15)

    def test_contact_and_recoil(self):
        # Undamaged bus nose +3.50; opposing sedan nose -2.05.
        self.assertAlmostEqual(cm.progress(cm.IMPACT)+3.5,cm.car_progress(cm.IMPACT)-2.05,places=7)
        self.assertGreater(cm.car_progress(cm.IMPACT+8),cm.car_progress(cm.IMPACT))
        self.assertGreater(cm.lane(cm.TRIP),cm.lane(cm.IMPACT))

    def test_roll_is_bounded_and_settles(self):
        rolls=[cm.roll(f) for f in range(650,1200)]
        self.assertGreaterEqual(min(rolls),math.radians(-3.01))
        self.assertLessEqual(max(rolls),math.radians(96.01))
        self.assertLess(max(abs(b-a)*30 for a,b in zip(rolls,rolls[1:])),2)
        self.assertAlmostEqual(cm.roll(cm.SETTLED),cm.roll(3300))
        self.assertAlmostEqual(cm.progress(cm.SETTLED),cm.progress(3300))

    def test_ground_support_is_finite(self):
        for x in range(-10,14):
            for y in range(-30,20):self.assertTrue(math.isfinite(cm.surface(x,y)))
        self.assertGreater(cm.surface(4.8,0),cm.surface(0,0))

if __name__=='__main__':unittest.main()

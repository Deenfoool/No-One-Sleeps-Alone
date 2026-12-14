"""Deterministic cinematic crash timing; Blender adapter supplies ground support.

Authored motion, not a reconstruction or a certified crash-physics solver.
"""
import math
import intro_landscape_math as land

IMPACT=936
TRIP=960
SIDE_HIT=1008
SETTLED=1058

def smooth(a,b,t):
    t=max(0,min(1,(t-a)/(b-a)))
    return t*t*(3-2*t)

def linear(keys,frame):
    for (a,v),(b,w) in zip(keys,keys[1:]):
        if a<=frame<=b:return v+(w-v)*(frame-a)/(b-a)
    return keys[0][1] if frame<keys[0][0] else keys[-1][1]

def eased(keys,frame):
    for (a,v),(b,w) in zip(keys,keys[1:]):
        if a<=frame<=b:return v+(w-v)*smooth(a,b,frame)
    return keys[0][1] if frame<keys[0][0] else keys[-1][1]

def progress(frame):
    return linear([(650,-34.7),(735,-26),(751,-24),(850,-13.5),(900,-7.2),(936,-3.3),(944,-2.5),(960,-1.5),(980,-.1),(1008,1),(1030,1.7),(1058,1.8)],frame)

def roll(frame):
    return math.radians(eased([(650,0),(936,0),(944,.8),(956,-3),(966,5),(980,28),(994,59),(1008,88),(1014,96),(1024,87),(1036,91.2),(1058,90)],frame))

def lane(frame):
    return linear([(650,2.14),(735,1.6),(936,1.6),(944,2.1),(960,3.2),(980,4.0),(1008,4.42),(1058,4.5)],frame)

def pitch(frame):return math.radians(eased([(650,0),(936,0),(944,-3.5),(960,1),(980,1.5),(1008,-.5),(1058,0)],frame))

def yaw(frame):
    return -math.atan(land.road_slope(progress(frame)))+eased([(650,-.055),(735,0),(936,0),(944,-.08),(960,-.18),(980,-.12),(1008,.06),(1058,.12)],frame)

def car_progress(frame):return linear([(751,62),(850,33),(900,12.8),(920,6),(936,2.25),(944,2.65),(960,3.7),(980,4.7),(1010,4.9)],frame)
def car_lane(frame):return linear([(751,-1.5),(850,-1.5),(900,-.2),(920,.45),(936,.55),(944,.15),(960,-.7),(990,-2.2),(1058,-2.25)],frame)

def front_damage(point):
    x,y,z=point
    weight=smooth(2.18,3.51,y)*(.4+.6*math.exp(-((x+.55)/.76)**2))
    lower=1-smooth(1.3,1.9,z)
    roof=smooth(2.5,2.9,z)
    crush=(.76*lower+.22*(1-lower))*(1-roof)+.15*roof
    return (x+.06*weight*math.sin(z*7),y-crush*weight,z+weight*(.075*math.sin(x*8+z*4)*lower-.055*(1-lower)))

def side_damage(point):
    x,y,z=point;weight=smooth(.68,1.28,x)*smooth(.55,1.3,z)
    return (x-.15*weight,y+.035*weight*math.sin(y*13),z-.10*weight*smooth(2.4,2.92,z))

def surface(x,y):
    distance=land.road_distance(x,y)
    if distance<=3.6:return land.road_z(y)+.025+.065*max(0,1-(distance/3.6)**2)
    if distance<=6.6:return land.ground(x,y)+max(0,1-abs(distance-4.9)/1.6)*(.35+.20*math.sin(y*.19)**2)
    return land.ground(x,y)

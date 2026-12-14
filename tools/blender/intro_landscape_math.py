"""Deterministic metre-scale terrain/road contract shared by authoring and checks."""
import math

WIDTH=440.0
DEPTH=560.0
CENTER=(45.0,15.0)
SEED=1042

def smooth(a,b,value):
    t=max(0.0,min(1.0,(value-a)/(b-a)))
    return t*t*(3-2*t)

def road_x(y):
    return (24*math.sin(y/54)+10*math.sin(y/120))*(1-math.exp(-(y/35)**2))

def road_slope(y):return (road_x(y+.1)-road_x(y-.1))/.2
def road_z(y):return .25*math.sin(y/65)+.65*(1-math.cos(y/110))

def road_point(y,lane=0):
    dx=road_slope(y);length=math.hypot(1,dx)
    return (road_x(y)+lane/length,y-lane*dx/length,road_z(y))

def road_distance(x,y):return abs(x-road_x(y))/math.hypot(1,road_slope(y))

def ground(x,y):
    hills=3.2*math.sin(x/46+.4)*math.cos(y/59)+2*math.sin(y/29+x/97)+.7*math.sin(x/11)*math.sin(y/13)
    hills+=5*math.exp(-((x+94)/48)**2-((y+70)/74)**2)
    hills+=6*math.exp(-((x-130)/75)**2-((y-166)/68)**2)
    distance=road_distance(x,y)
    blend=smooth(4.5,15,distance)
    value=road_z(y)*(1-blend)+hills*blend
    # A level foundation and yard belonging to the existing authored house.
    pad=math.hypot(max(0,abs(x-114)-14),max(0,abs(y-16)-10))
    return value*smooth(0,12,pad)

def ribbon_point(y,lane):
    x,py,z=road_point(y,lane)
    return x,py,z+.025+.065*max(0,1-(lane/3.6)**2)

def excluded_tree(x,y):
    if road_distance(x,y)<7.4:return True
    if 96<x<135 and -16<y<34:return True
    if 5<x<106 and -7<y<14:return True
    # Give the exit camera an unobstructed view of the wreck and six survivors.
    if 5<x<21 and -18<y<9:return True
    return False

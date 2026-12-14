"""Original 110-second mono effects stem. No sampled voices or music."""
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
R=32000
rng=np.random.default_rng(413)
out=np.zeros(R*110)
def fx(frame,duration,amp,lo,hi=0,attack=.01,tail=3):
    i=round((frame-1)*R/30)
    t=np.arange(min(round(duration*R),len(out)-i))/R
    if hi:
        w=sosfilt(butter(3,[lo,hi],fs=R,btype='bandpass',output='sos'),rng.normal(size=len(t)))
        w/=max(.001,np.std(w))
    else:w=np.sin(2*np.pi*lo*t)
    out[i:i+len(t)]+=amp*w*np.minimum(1,t/attack)*np.exp(-tail*t/duration)*np.minimum(1,(duration-t)*25)
for f in list(range(1,930,63))+list(range(1351,3199,68)):
    fx(f,4.7,.035,80,440,1.25,1.3);fx(f,4,.013,700,2100,1.4,1.5)
for f in range(1,937,4):
    rate=43+6*np.sin(f/82)+2*np.sin(f/21)
    for k in (1,2,4):fx(f,.22,.11/k,rate*k,attack=.043,tail=1.5)
    fx(f,.27,.028,150,730,.04)
for f in range(16,930,42):fx(f,.17,.029,420,1550)
fx(608,1.12,.105,130,1600,.44,1)
fx(905,1.07,.08,570,1230,.55,1)
for f in (936,943,965,982,991):
    for lo,hi,amp in [(33,134,.37),(280,3700,.18),(4400,12400,.1)]:fx(f,.58,amp,lo,hi,tail=5)
    for j in range(23):fx(f+rng.uniform(0,9),.145,.058,rng.uniform(3300,9300))
fx(1000,7,.044,2960,attack=.11)
for a in [1351,1413,1479,1547,1682,1619]:
    fx(a+14,.4,.037,230,940);fx(a+45,.32,.115,60,650)
for i,end in enumerate([3032,3086,3134,3182,2291,2483]):
    for f in np.arange(1904+i*6,end,10.8+i*.38):
        level=.023 if f<2850 else .03
        fx(f,.16,level,53,225);fx(f,.18,level*.77,1050,5100)
    for f in np.arange(1940+i*10,end,39+i*2):fx(f,.46,.012,460,1730,.11)
fx(2304,.62,.16,52,530)
for f in [3008,3191]:
    fx(f,.7,.04,488,562,.11);fx(f,.33,.06,110,400)
fx(3214,.49,.3,42,178);fx(3216,.28,.094,1130,2620)
out[int(107.3*R):]*=np.linspace(1,0,len(out[int(107.3*R):]))
write('D:/NoOneSleepsAlone/intro-cutscene/escape13.wav',R,(np.tanh(out*1.6)*30000).astype('int16'))

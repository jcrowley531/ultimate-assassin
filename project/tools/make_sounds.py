# Makes the game's sound effects from scratch. Run: python3 tools/make_sounds.py
import numpy as np, wave, os
R=44100; rng=np.random.default_rng(4); out=os.path.join(os.path.dirname(__file__),'..','assets','sounds')
t=lambda s:np.arange(int(R*s))/R
def lp(x,k):
    y=np.zeros_like(x);a=0
    for i,v in enumerate(x):a+=k*(v-a);y[i]=a
    return y
def save(n,x,g=.8):
    x=x/np.max(np.abs(x))*g;x[-200:]*=np.linspace(1,0,200)
    with wave.open(f'{out}/{n}.wav','wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((x*32767).astype('<i2').tobytes())
def shot(f,d,snap):  # spring clack, then a hollow pop of air
    q=t(d);n=rng.normal(size=len(q));ph=2*np.pi*np.cumsum(f*(1+1.6*np.exp(-q*45)))/R
    return np.sin(ph)*np.exp(-q*26)+.7*lp(n,.25)*np.exp(-q*34)+snap*(n-lp(n,.4))*np.exp(-q*160)
save('shot0',shot(105,.45,.5));save('shot1',shot(165,.35,.5));save('shot2',shot(240,.28,.6),.7)
rng.normal(size=len(t(.09)))  # keeps the sounds below the same as before
# footsteps: a soft heel, then a softer toe, each easing in and out so nothing clicks. Four, so they don't repeat.
sr=np.random.default_rng(21)
def step(heel,gap):
    q=t(.24);bump=lambda at,rise,fall:np.where(q<at,0,np.sin(np.clip((q-at)/rise,0,1)*np.pi/2)**2*np.exp(-np.maximum(0,q-at-rise)/fall))
    soft=lambda k:lp(lp(lp(sr.normal(size=len(q)),k),k),k)
    unit=lambda x:x/np.std(x)
    low=np.sin(2*np.pi*np.cumsum(heel*(1+.25*np.exp(-q*30)))/R)
    x=(low+.55*unit(soft(.11)))*bump(0,.014,.028)+(.35*low+.40*unit(soft(.13)))*bump(gap,.018,.030)
    return x*np.sin(np.clip((.24-q)/.06,0,1)*np.pi/2)**2
for i,(f,g) in enumerate([(128,.060),(118,.068),(137,.055),(123,.064)]):save(f'step{i}',step(f,g),.5)
def notes(fs,gap,d,dec):
    x=np.zeros(int(R*(gap*len(fs)+d)))
    for i,f in enumerate(fs):
        q=t(d);y=(np.sin(2*np.pi*f*q)+.35*np.sin(4*np.pi*f*q)+.15*np.sin(6*np.pi*f*q))*np.exp(-q*dec)*np.minimum(1,q*300);s=int(R*gap*i);x[s:s+len(y)]+=y
    return x
save('tag',notes([784,1175,1568],.055,.35,11),.6);save('out',notes([392,311,233],.13,.4,7),.6)
save('beep',notes([660],0.01,.16,18),.4);save('go',notes([990,1320],.07,.4,8),.5);save('win',notes([523,659,784,1047],.12,.7,5),.6)
q=t(.16);c=lambda a:(rng.normal(size=len(q))*np.exp(-np.maximum(0,q-a)*240)*(q>a));save('load',lp(c(.0)+1.3*c(.075),.5),.5)
q=t(.5);sq=np.sin(2*np.pi*np.cumsum(330+90*np.sin(q*17))/R)*(.5+.5*np.sin(2*np.pi*31*q))*np.exp(-((q-.2)/.13)**2);th=lp(rng.normal(size=len(q)),.12)*np.exp(-np.maximum(0,q-.36)*30)*(q>.36);save('gate',.35*sq+2.2*th,.6)
q=t(.05);save('click',lp(rng.normal(size=len(q)),.5)*np.exp(-q*140),.3)

# the fanfare for tagging all five
import numpy as _n, wave as _w, os as _o
def _hero(R=44100):
    def brass(f, d):
        q = _n.arange(int(R * d)) / R; ph = 2 * _n.pi * f * q + .12 * _n.sin(2 * _n.pi * 5.5 * q)
        return sum(_n.sin(k * ph) / k ** 1.4 for k in range(1, 9)) * _n.minimum(1, q * 40) * _n.minimum(1, (d - q) * 10)
    x = _n.zeros(int(R * 2.3))
    for at, d, chord in [(0, .14, (392, 523)), (.16, .14, (392, 523)), (.32, .14, (392, 523)), (.48, .34, (523, 659, 784)), (.86, .2, (466, 587, 698)), (1.08, 1.15, (523, 659, 784, 1047))]:
        for f in chord:
            y = brass(f, d); x[int(at * R):int(at * R) + len(y)] += y
    x = _n.tanh(x / _n.max(_n.abs(x)) * 1.4) * .55
    with _w.open(_o.path.join(_o.path.dirname(_o.path.abspath(__file__)), '..', 'assets', 'sounds', 'hero.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
_hero()

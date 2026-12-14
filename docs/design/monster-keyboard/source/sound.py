import numpy as np, wave
SR=48000;T=28.5;N=int(SR*T);out=np.zeros(N)
rng=np.random.default_rng(3)
def add(t,sig,g=1.0):
    i=int(t*SR);n=min(len(sig),N-i)
    if n>0 and i>=0: out[i:i+n]+=sig[:n]*g
def env(n,a=0.002,d=0.08):
    t=np.arange(n)/SR;return np.minimum(t/a,1)*np.exp(-t/d)
def click(f=2400,d=0.03,body=180):
    n=int(SR*0.12);t=np.arange(n)/SR
    s=rng.standard_normal(n)*env(n,0.0005,0.004)*0.6+np.sin(2*np.pi*f*t)*env(n,0.0005,d*0.3)*0.3+np.sin(2*np.pi*body*t)*env(n,0.001,0.035)*0.8
    return s
def thunk(f=90):
    n=int(SR*0.35);t=np.arange(n)/SR
    return np.sin(2*np.pi*f*t*(1-0.3*t))*env(n,0.001,0.09)+rng.standard_normal(n)*env(n,0.0005,0.01)*0.4
def whoosh(d=0.8):
    n=int(SR*d);x=rng.standard_normal(n);y=np.zeros(n);a=0
    for i in range(n):
        k=0.02+0.25*np.sin(np.pi*i/n); a+=k*(x[i]-a); y[i]=a
    return y*np.sin(np.pi*np.arange(n)/n)**2*1.4
def tone(fs,d,a=0.01,dec=1.2):
    n=int(SR*d);t=np.arange(n)/SR;s=sum(np.sin(2*np.pi*f*t)/(k+1) for k,f in enumerate(fs))
    return s*np.minimum(t/a,1)*np.exp(-t/dec)
# blueprint pen
for k in range(60): add(0.5+k*0.035+rng.random()*0.02, rng.standard_normal(int(SR*0.03))*env(int(SR*0.03),0.003,0.01), 0.05)
# build landings
for r in range(6):
    for c in range(10):
        t=3.75+(4.6-r*0.92)*0.32+c/10*0.22+0.3
        add(t, thunk(70+rng.random()*40), 0.22)
add(3.2, tone([55,82.5],1.5,0.2,0.8),0.35)
# presses
PRESS=[9.0,9.45,9.9,10.35,12.0,13.3,13.65,14.0,14.35,14.7,16.6,17.85,18.2,18.55,18.9,19.25,20.55,22.0,22.9,23.15]
for t in PRESS: add(t, click(2200+rng.random()*600), 0.55)
# catalog chime
add(10.6, tone([880,1320],0.8,0.005,0.35),0.12)
# morphs
for t in [12.15,16.75,24.1]:
    add(t, whoosh(0.8),0.25)
    for j in range(14): add(t+0.45+j*0.025+rng.random()*0.02, click(3000,0.02,300),0.18)
# pallet blocks
for i in range(60): add(14.75+i*(1.45/60)*1.0+0.08, thunk(110+rng.random()*30),0.13)
add(16.25, tone([660,990],0.6,0.005,0.3),0.1)
# beam dims
add(19.5, tone([1760],0.4,0.003,0.15),0.06)
# sun flash and night
add(20.7, tone([1046,1568,2093],1.2,0.01,0.6),0.12)
add(22.1, tone([65,98],1.4,0.05,0.7),0.35)
# finale
add(25.8, tone([49,73.5,98,147],3.5,0.02,1.6),0.4)
out=out/np.max(np.abs(out))*0.85
w=wave.open('sound.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype(np.int16).tobytes());w.close()
print('ok')

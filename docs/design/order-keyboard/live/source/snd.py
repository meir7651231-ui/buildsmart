import numpy as np, wave, json, sys
log=json.load(open(sys.argv[1]));T=float(sys.argv[2]);SR=48000;N=int(SR*T);out=np.zeros(N);rng=np.random.default_rng(7)
def add(t,s,g=1):
    i=int(t*SR);n=min(len(s),N-i)
    if n>0 and i>=0: out[i:i+n]+=s[:n]*g
def env(n,a,d):t=np.arange(n)/SR;return np.minimum(t/a,1)*np.exp(-t/d)
def key():n=int(SR*.09);t=np.arange(n)/SR;return rng.standard_normal(n)*env(n,.0004,.003)*.45+np.sin(2*np.pi*2300*t)*env(n,.0005,.005)*.25+np.sin(2*np.pi*170*t)*env(n,.001,.028)*.8
def tick():n=int(SR*.02);t=np.arange(n)/SR;return np.sin(2*np.pi*(4000+rng.random()*500)*t)*env(n,.0003,.003)
def thunk():n=int(SR*.3);t=np.arange(n)/SR;return np.sin(2*np.pi*62*t)*env(n,.001,.09)+np.sin(2*np.pi*124*t)*env(n,.001,.04)*.4+rng.standard_normal(n)*env(n,.0005,.006)*.3
def tone(fs,d,a=.01,dec=.4):n=int(SR*d);t=np.arange(n)/SR;return sum(np.sin(2*np.pi*f*t)/(k+1) for k,f in enumerate(fs))*np.minimum(t/a,1)*np.exp(-t/dec)
G={'key':(key,.55),'tick':(tick,.14),'thunk':(thunk,.7),'ok':(lambda:tone([880,1320],.4,.004,.18),.12),'send':(lambda:tone([523,659,784,1047],1.6,.01,.7),.3)}
for ms,k in log:
    f,g=G[k];add(ms/1000,f(),g)
# soft pad under intro & finale
add(0,tone([110,165,220],3.5,.4,1.6),.18)
out=out/max(1e-9,np.max(np.abs(out)))*.85
w=wave.open(sys.argv[3],'wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype(np.int16).tobytes());w.close();print('ok',len(log))

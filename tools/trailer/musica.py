# Fondo tenso hecho acá (sin licencias ni gastos): zumbido grave, latido, tic y subidas. musica.py salida.wav segundos "t1,t2,…" (golpes en los cambios de capítulo)
import sys, numpy as np, wave
sr=48000; T=float(sys.argv[2]); n=int(T*sr); t=np.arange(n)/sr; rng=np.random.default_rng(3)
hits=[float(x) for x in sys.argv[3].split(',') if x]
bpm=100; b=60/bpm
def lp(x,fc):
    # pasabajos por FFT, suave
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/sr); return np.fft.irfft(X/(1+(f/fc)**4),len(x))
notas=[36.71,36.71,43.65,34.65]            # re, re, fa, do#
out=np.zeros((n,2))
bar=8*b
for i in range(int(T/bar)+1):
    a=int(i*bar*sr); z=min(n,int((i+1)*bar*sr+0.6*sr)); 
    if a>=n: break
    m=z-a; u=np.arange(m)/sr; f=notas[i%4]
    e=np.clip(u/0.8,0,1)*np.clip((m/sr-u)/0.6,0,1)
    for ch,d in ((0,0.997),(1,1.003)):
        s=sum(np.sin(2*np.pi*f*k*d*u+k)/k**1.25*(1+0.35*np.sin(2*np.pi*(0.11*k)*u+k)) for k in range(1,9))
        out[a:z,ch]+=0.085*e*s
def suma(x,at,g,pan=0.0):
    a=int(at*sr)
    if a>=n or a<0: return
    m=min(len(x),n-a); out[a:a+m,0]+=x[:m]*g*(1-pan); out[a:a+m,1]+=x[:m]*g*(1+pan)
u=np.arange(int(0.42*sr))/sr
bombo=np.sin(2*np.pi*(44*u+18*(1-np.exp(-u*22))))*np.exp(-u*9)
r=rng.standard_normal(int(0.05*sr)); tic=(r-lp(r,5000))*np.exp(-np.arange(len(r))/sr*130)
u2=np.arange(int(3.0*sr))/sr
ruido=lp(rng.standard_normal(len(u2)),700)
golpe=(np.sin(2*np.pi*(30*u2+20*(1-np.exp(-u2*6))))*np.exp(-u2*1.7)+0.8*ruido*np.exp(-u2*5))
u3=np.arange(int(3.2*sr))/sr; r3=rng.standard_normal(len(u3)); 
sube=(r3-lp(r3,900)); sube=lp(sube,5000)*(u3/3.2)**3*0.5+0.25*np.sin(2*np.pi*(120*u3+60*u3**2))*(u3/3.2)**2.5
E0=lambda x:np.interp(x/T,[0,0.1,0.3,0.75,0.95,1],[0.25,0.6,0.8,1.0,1.0,0.2])
k=0
while k*b<T-4:
    x=k*b
    if x>9:
        g=E0(x)
        if k%4==0: suma(bombo,x,0.42*g); suma(bombo,x+0.28*b*2,0.24*g)
        if x>T*0.3 and k%4==2: suma(bombo,x,0.26*g)
        for q in range(4 if x>T*0.55 else 2): suma(tic,x+q*b/(4 if x>T*0.55 else 2),0.10*g*(1.0 if q==0 else 0.55),0.35*(-1)**q)
    k+=1
for h in hits:
    suma(golpe,h,0.55); suma(sube,h-3.2,0.28)
out=np.tanh(out*1.25)*0.7
f=np.ones(n); f[:sr*2]=np.linspace(0,1,sr*2); f[-sr*3:]=np.linspace(1,0,sr*3); out*=f[:,None]
w=wave.open(sys.argv[1],'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes((np.clip(out,-1,1)*32767).astype('<i2').tobytes()); w.close()
print('pico',np.abs(out).max(),'rms dB',20*np.log10(np.sqrt((out**2).mean())))

import re,json,os,subprocess,numpy as np
D=os.path.dirname(os.path.abspath(__file__)); S=44100
def leer(f): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-f','f32le','-ac','1','-ar',str(S),'-'],capture_output=True).stdout,np.float32).astype(float)
def cargar(k):
    a=json.load(open(f'{D}/{k}.json'))['alignment']; return leer(f'{D}/{k}.mp3'),''.join(a['characters']),a['character_start_times_seconds'],a['character_end_times_seconds']
def env(x,ms=10):
    m=int(ms/1000*S); return np.sqrt(np.convolve(x*x,np.ones(m)/m,'same')+1e-12)
def silencio(e,i,r):             # el punto más callado alrededor
    a=max(0,i-r); return a+int(np.argmin(e[a:min(len(e),i+r)]))
def corte(b,t,desde=0,aislada=False):
    x,s,i0,i1=b; k=re.search(r'(?<!\w)'+re.escape(t.lower())+r'(?!\w)' if t[-1]!='.' else r'(?<!\w)'+re.escape(t.lower()),s.lower()[desde:]).start()+desde; e=env(x); a=int(i0[k]*S); z=int(i1[k+len(t)-1]*S)
    if aislada:                    # suelta: se queda con lo que suena entre los dos silencios
        a=max(0,a-int(.08*S)); z=min(len(x),z+int(.10*S)); q=np.where(e[a:z]>e[a:z].max()*.06)[0]; a,z=a+q[0]-int(.008*S),a+q[-1]+int(.02*S); a=max(a,0)
    else: a,z=silencio(e,a,int(.035*S)),silencio(e,z,int(.035*S))
    if not aislada and k+len(t)<len(s) and s[k+len(t)] in '.,':        # termina frase: hasta que se apaga
        q=np.where(e[z:z+int(.4*S)]<e.max()*.03)[0]; z+=int(q[0]) if len(q) else 0
    y=x[a:z].copy(); f=int(.004*S); y[:f]*=np.linspace(0,1,f); y[-f:]*=np.linspace(1,0,f); return y
def nivel(y): return y*.12/np.sqrt((y[np.abs(y)>np.abs(y).max()*.1]**2).mean())
def cola(y):                     # cuánto se apaga al final: ahí entra la siguiente (el legato del probador)
    e=env(y); m=np.median(e[e>e.max()*.06]); k=np.where(e>m*.35)[0][-1]; return min(int(.08*S),len(y)-k)
def unir(ps,oclus,pausas={},solape=.5):
    o=nivel(ps[0])
    for n in range(1,len(ps)):
        y=nivel(ps[n])
        if n in pausas: o=np.concatenate([o,np.zeros(int(pausas[n]*S)),y]); continue
        if oclus[n]: o=np.concatenate([o,np.zeros(int(.03*S)),y]); continue
        j=min(int(.010*S+solape*cola(ps[n-1])),len(o),len(y)); r=np.zeros(len(o)+len(y)-j); r[:len(o)]+=o; r[len(o)-j:]+=y; o=r
    return o
def oc(l): return [w[0].lower() in 'ptkcq' and not w.lower().startswith(('ce','ci')) for w in l]
def acortar(y,f):                # la sílaba suelta sale larga: se comprime sin cambiar el tono
    q=subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar',str(S),'-ac','1','-i','-','-af','atempo=%.3f'%f,'-f','f32le','-'],input=y.astype(np.float32).tobytes(),capture_output=True).stdout; return np.frombuffer(q,np.float32).astype(float)
F=['Vigila la puerta del banco','He visto a alguien en la escalera']
def hacer():
    si,pa,tr,en=[cargar(k) for k in('silabas','palabras','trozos','entera')]; R={}
    sl=[['Vi.','Gi.','La.','La.','Puer.','Ta.','Del.','Ban.','Co.'],['He.','Vis.','To.','a','Al.','Guien.','En.','La.','Es.','Ca.','Le.','Ra.']]
    def sil(t):
        if t=='a': return acortar(corte(pa,'A.',pa[1].index('Visto')+6,True),1.6)
        return acortar(corte(si,t.rstrip('.')+'.',si[1].index(']'),True),1.9)
    R['silabas']=[unir([sil(t) for t in l],oc(l)) for l in sl]
    wl=[['Vigila','La','Puerta','Del','Banco'],['He','Visto','A','Alguien','En','La','Escalera']]
    R['palabras']=[unir([acortar(corte(pa,t+'.',pa[1].index(']'),True),1.45 if len(t)<4 else 1.25) for t in l],oc(l)) for l in wl]
    c=lambda t:corte(tr,t)
    R['trozos']=[unir([c('Vigila la puerta'),corte(tr,'del banco')],[0,0]),unir([c('He visto a alguien'),c('en la escalera')],[0,0])]
    R['entera']=[nivel(corte(en,t)) for t in F]
    return R
def esc(f,y):
    y=np.tanh(np.asarray(y)); subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(S),'-ac','1','-i','-','-b:a','128k',f],input=y.astype(np.float32).tobytes(),check=True)
def sala(y,lejos=.62,rt=1.0,seed=3):  # el guardia en el fondo del salón: menos agudos, rebotes y eco
    r=np.random.default_rng(seed); n=int(rt*S); t=np.arange(n)/S; h=r.normal(size=n)*np.exp(-6.9*t/rt); W=np.fft.rfftfreq(n,1/S); h=np.fft.irfft(np.fft.rfft(h)/(1+(W/2600)**2)/(1+(120/np.maximum(W,1))**2),n); h[:int(.012*S)]=0; h/=np.sqrt((h**2).sum())
    for d,g in((.013,.5),(.021,.38),(.034,.3)): h[int(d*S)]+=g*.6
    m=len(y)+n; Y=np.fft.rfft(y,m); w=np.fft.rfftfreq(m,1/S); d=np.fft.irfft(Y/(1+(w/4200)**2)**.5,m); e=np.fft.irfft(Y*np.fft.rfft(h,m),m); o=d*(1-lejos)+e*lejos; return o*.75
if __name__=='__main__':
    R=hacer()
    for k,v in R.items(): print(k,[round(len(y)/S,2) for y in v]); esc(f'{D}/x_{k}.mp3',np.concatenate([v[0],np.zeros(int(.7*S)),v[1]]))

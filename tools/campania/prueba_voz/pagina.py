import base64,numpy as np,parselmouth as P
from parselmouth.praat import call
from unir import *
def tono(y,ref):                 # la melodía de una frase dicha de corrido, estirada a lo que dura ésta
    def f0(x):
        p=P.Sound(x/np.abs(x).max()*.9,S).to_pitch(.01,60,260).selected_array['frequency']; return p
    r=f0(ref); i=np.where(r>0)[0]; g=np.interp(np.arange(len(r)),i,r[i]); g=np.convolve(np.pad(g,6,'edge'),np.ones(13)/13,'valid')
    s=P.Sound(y/np.abs(y).max()*.9,S); m=call(s,'To Manipulation',.01,60,260); t=call('Create PitchTier','c',0,s.duration)
    for k in range(40): call(t,'Add point',(k+.5)/40*s.duration,float(np.interp(k/39*(len(g)-1),np.arange(len(g)),g)))
    call([t,m],'Replace pitch tier'); return nivel(call(m,'Get resynthesis (overlap-add)').values[0])
def pareja(y):                   # que ninguna sílaba grite más que otra
    e=env(y,60); return nivel(y*(np.maximum(e,.02))**-.45)
R=hacer(); si,pa,tr,en=[cargar(k) for k in('silabas','palabras','trozos','entera')]
i0=si[1].index(']'); j0=pa[1].index(']')
sil=lambda t:acortar(corte(si,t+'.',i0,True),1.9); pal=lambda t:acortar(corte(pa,t+'.',j0,True),1.45 if len(t)<4 else 1.25)
l=['Al','Guien','Vi','Gi','La','La','Es','Ca','Le','Ra']; w=['Alguien','Vigila','La','Escalera']
R['silabas'].append(unir([sil(t) for t in l],oc(l))); R['palabras'].append(unir([pal(t) for t in w],oc(w)))
R['trozos'].append(unir([corte(tr,'Queda uno'),corte(tr,'ahí abajo')],[0,0]))
ref=[R['entera'][0],R['entera'][1],R['entera'][0]]
for k in('silabas','palabras'): R[k+'_tono']=[tono(pareja(y),r) for y,r in zip(R[k],ref)]
amb=leer(AMB) if (AMB:=os.environ.get('AMB')) else None
def con(y,a=.05):
    z=sala(y); n=len(z)+int(.6*S); o=np.zeros(n); o[int(.3*S):int(.3*S)+len(z)]=z
    if amb is not None: b=np.resize(amb,n)[:n]; b=b/np.sqrt((b**2).mean())*a*.35; f=int(.25*S); b[:f]*=np.linspace(0,1,f); b[-f:]*=np.linspace(1,0,f); o+=b
    return o
def b64(y): esc(D+'/z.mp3',y); return base64.b64encode(open(D+'/z.mp3','rb').read()).decode()
N=[('silabas','1 · Sílabas sueltas','18 sílabas grabadas de a una y pegadas. Con esto se dice cualquier cosa.'),('silabas_tono','2 · Sílabas con tono de frase','Las mismas, con la melodía copiada de una frase dicha de corrido.'),('palabras','3 · Palabras sueltas','Palabras grabadas de a una y pegadas.'),('palabras_tono','4 · Palabras con tono de frase','Las mismas, con la melodía copiada.'),('trozos','5 · Trozos de frase','«Vigila la puerta» + «del banco»: medias frases que se combinan.'),('entera','6 · Frase entera','Como están hoy en el juego. Es la referencia.')]
T3=['Vigila la puerta del banco','He visto a alguien en la escalera','Alguien vigila la escalera']
h='';au=[]
for k,t,d in N:
    h+=f'<section><h2>{t}</h2><p>{d}</p>'
    for n,y in enumerate(R[k]):
        esc(f'{D}/f_{k}_{n}.mp3',y); esc(f'{D}/s_{k}_{n}.mp3',con(y)); txt=T3[n] if k!='trozos' or n<2 else 'Queda uno ahí abajo'
        h+=f'<div class=f><span>{txt}{" <i>(nunca se grabó así)</i>" if n==2 else ""}</span><button data-a={len(au)}>Sola</button><button data-a={len(au)+1}>En el juego</button></div>'; au+=[b64(y),b64(con(y))]
    h+='</section>'
open(f'{D}/prueba_voces.html','w').write('''<!doctype html><html lang=es><meta charset=utf8><meta name=viewport content="width=device-width,initial-scale=1"><title>Prueba de voces de los guardias</title><style>
body{margin:0;padding:18px 16px 60px;background:#12161b;color:#e8ebee;font:16px/1.45 system-ui,sans-serif;max-width:720px;margin:auto}h1{font-size:1.4rem;margin:0 0 6px}h2{font-size:1.05rem;margin:0}p{margin:2px 0 8px;color:#a3adb7;font-size:.92rem}section{border-top:1px solid #2b333c;padding:14px 0}.f{display:flex;flex-wrap:wrap;gap:8px;align-items:center;padding:6px 0}.f span{flex:1 1 220px}i{color:#a3adb7;font-size:.85rem}button{font:600 .9rem system-ui;padding:10px 14px;border-radius:8px;border:1px solid #3c4752;background:#1d242c;color:#e8ebee}button.on{background:#d9a441;color:#12161b;border-color:#d9a441}</style>
<h1>Prueba de voces de los guardias</h1><p><b>Sola</b>: la voz limpia. <b>En el juego</b>: el guardia al fondo del salón, con eco y el ambiente de fondo.</p>'''+h+'<script>const A='+json.dumps(au)+''';let s,b;document.querySelectorAll("button").forEach(x=>x.onclick=()=>{if(s){s.pause();b.classList.remove("on")}s=new Audio("data:audio/mpeg;base64,"+A[x.dataset.a]);b=x;x.classList.add("on");s.onended=()=>x.classList.remove("on");s.play()})</script></html>''')
print({k:[round(len(y)/S,1) for y in v] for k,v in R.items()})

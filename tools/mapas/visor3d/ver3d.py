import json,sys,os,io,zlib,base64,math,numpy as np
from PIL import Image,ImageFilter
T=os.environ['SALIDA']   # carpeta con av3d/malla (hornear.py modo malla) y este ver3d.html; correr desde Cinema3DSHR/prerender/mapas
sys.path.insert(0,'.')
import materiales as Q
d=json.load(open(T+'/av3d/malla/avion.json'));A=np.fromfile(T+'/av3d/malla/avion.bin',np.float32).reshape(-1,3,5);S=json.load(open('datos/avion.json'))
tex=[];sig=[];mats=[];bl=[];k=0;n0=0
def capa(l,x):
    if x not in l:l.append(x)
    return l.index(x)
for m in d['mats']:
    t=A[k:k+m['tri']];k+=m['tri'];b,_,x=m['n'].partition('#')
    if b=='acero_brillo':                      # remaches redondos de 2 cm: fuera, sólo en este visor
        e=np.linalg.norm(t[:,1,:3]-t[:,0,:3],axis=1);e2=np.linalg.norm(t[:,2,:3]-t[:,0,:3],axis=1);t=t[(np.maximum(e,e2)>.0135)|(t[:,:,1].max(1)<.02)]
    if not len(t):continue
    f=m['tex']
    if x.startswith('pint'):f='recursos/textos/%s.png'%x.split('_')[1].split('@')[0]
    o={'c':[round(float(v),3) for v in m['c']],'n':len(t)*3,'o':n0,'t':-1,'s':-1,'r':1,'e':m['em'],'k':0.3 if b in('acero_brillo','acero_cepillado','alu_claro','alu_bandeja') else 0,'roja':int(b=='baliza_roja')}
    if f and os.path.exists(f):o['s']=capa(sig,f);o['pint']=int(x.startswith('pint'))
    elif b in Q.T:o['t']=capa(tex,Q.T[b][0]);o['r']=Q.T[b][2]
    n0+=len(t)*3;mats.append(o)
    v=np.zeros((len(t)*3,6),np.int16);v[:,:3]=np.round(t[:,:,:3].reshape(-1,3)*900);v[:,4:]=np.round(np.clip(t[:,:,3:].reshape(-1,2),-1,2)*10000);bl.append(v)
V=np.concatenate(bl);print('triángulos',len(V)//3)
X0,Z0,C=-35,-11,.1;W,H=690,220;alt=np.zeros((H,W),np.float32);blo=np.zeros((H,W),np.uint8);XX,ZZ=np.meshgrid(X0+(np.arange(W)+.5)*C,Z0+(np.arange(H)+.5)*C)
for p in S['partes']:
    if not p.get('solid') or 't' not in p:continue
    r=math.radians(p.get('rot',0));x,z=XX-p['c'][0],ZZ-p['c'][1];a=np.abs(x*math.cos(r)+z*math.sin(r));c=np.abs(-x*math.sin(r)+z*math.cos(r));w,h,q=p['t']
    if p['y0']<1.6 and p['y0']+h>.4:blo[(a<w/2+.28)&(c<q/2+.28)]=255
    if not p.get('solo_jugador') and p['y0']<2.2 and h>.3:g=(a<w/2)&(c<q/2);alt[g]=np.maximum(alt[g],min(p['y0']+h,3))
u8=lambda a:Image.fromarray(np.uint8(np.clip(a/3,0,1)*255))
som=np.dstack([np.asarray(u8(alt).filter(ImageFilter.GaussianBlur(3.2))),np.asarray(u8(alt).filter(ImageFilter.GaussianBlur(11))),blo])
def b64(im,f,**k):
    o=io.BytesIO();im.save(o,f,**k);return 'data:image/%s;base64,'%f.lower()+base64.b64encode(o.getvalue()).decode()
P=lambda n:next(p for p in('recursos/tex/%s/diff.jpg'%n,'../hacienda/tex/%s/diff.jpg'%n) if os.path.exists(p))
def lum(n):
    a=np.asarray(Image.open(P(n)).convert('L').resize((1024,1024)),np.float32);a=(a/a.mean());return Image.fromarray(np.uint8(np.clip(a*110,0,255)))
z=zlib.compress(V.tobytes(),9)
J={'mats':mats,'tex':[b64(lum(n),'JPEG',quality=80) for n in tex],'sig':[b64(Image.open(f).convert('RGBA').resize((512,256)),'WEBP',quality=85) for f in sig],'som':b64(Image.fromarray(som),'PNG'),'bal':S['balizas']}
h=open(T+'/ver3d.html').read().replace('/*DATOS*/','const J='+json.dumps(J,separators=(',',':'))+';const B="'+base64.b64encode(z).decode()+'";')
open(T+'/avion_3d.html','w').write(h);print(len(h)//1024,'KB',len(tex),len(sig),blo.mean())

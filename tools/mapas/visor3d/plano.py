import os,json,sys,math,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
T=os.environ['SALIDA']   # carpeta con av3d/malla (hornear.py modo malla) y este ver3d.html; correr desde Cinema3DSHR/prerender/mapas
sys.path.insert(0,'.')
import materiales as Q
d=json.load(open(T+'/av3d/malla/avion.json'));A=np.fromfile(T+'/av3d/malla/avion.bin',np.float32).reshape(-1,3,5)
P=44;X0,Z0,X1,Z1=-34.5,-10,33.5,10;W,H=int((X1-X0)*P),int((Z1-Z0)*P)
zb=np.full(W*H,-9.,np.float32);col=np.zeros((W*H,3),np.float32);rng=np.random.default_rng(1);k=0
def lin(c): return np.asarray(c,np.float32)
for m in d['mats']:
    t=A[k:k+m['tri']];k+=m['tri'];p=t[:,:,:3]
    ok=(p[:,:,1].max(1)<2.75)&(p[:,:,1].min(1)>-.35);t=t[ok];p=p[ok]
    if not len(p) or 'pint' in m['n'].partition('#')[2]:continue
    n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);ar=np.abs(n[:,1])/2;ny=np.abs(n[:,1])/(np.linalg.norm(n,axis=1)+1e-9)
    c=np.minimum(np.ceil(ar*P*P*5).astype(int)+1,2000000);i=np.repeat(np.arange(len(p)),c)
    u=rng.random((len(i),2),np.float32);f=u.sum(1)>1;u[f]=1-u[f]
    q=p[i,0]+(p[i,1]-p[i,0])*u[:,:1]+(p[i,2]-p[i,0])*u[:,1:]
    b=m['n'].split('#')[0];C=np.tile(lin(m['c']),(len(i),1))
    if m['tex']:
        im=np.asarray(Image.open(m['tex']).convert('RGB'),np.float32)/255;uv=t[i,0,3:]+(t[i,1,3:]-t[i,0,3:])*u[:,:1]+(t[i,2,3:]-t[i,0,3:])*u[:,1:]
        C=im[np.clip((uv[:,1]*im.shape[0]).astype(int),0,im.shape[0]-1),np.clip((uv[:,0]*im.shape[1]).astype(int),0,im.shape[1]-1)]**2.2
    elif b in Q.T:
        im=np.asarray(Image.open(next(p for p in ('recursos/tex/%s/diff.jpg'%Q.T[b][0],'../hacienda/tex/%s/diff.jpg'%Q.T[b][0]) if os.path.exists(p))).convert('L'),np.float32);im/=im.mean();r=Q.T[b][2];s=im.shape[0]
        C*=im[(q[:,2]/r*s).astype(int)%s,(q[:,0]/r*im.shape[1]).astype(int)%im.shape[1]][:,None]**1.3
    C=C*(.45+.55*ny[i])[:,None]
    x=((q[:,0]-X0)*P).astype(int);z=((q[:,2]-Z0)*P).astype(int);g=(x>=0)&(x<W)&(z>=0)&(z<H);ix=(z*W+x)[g];y=q[g,1];C=C[g]
    o=np.argsort(y,kind='stable');ix,y,C=ix[o],y[o],C[o]
    l=np.full(W*H,-1,np.int64);l[ix]=np.arange(len(ix));s=np.nonzero(l>=0)[0];j=l[s];w=y[j]>zb[s];zb[s[w]]=y[j[w]];col[s[w]]=C[j[w]]
zb=zb.reshape(H,W);col=col.reshape(H,W,3);v=zb>-9
h=np.where(v,np.maximum(zb,0),0);hi=Image.fromarray(np.uint8(np.clip(h/2.75,0,1)*255))
bl=np.asarray(hi.filter(ImageFilter.GaussianBlur(13)),np.float32)/255*2.75
sh=np.clip(1-np.clip(bl-h,0,3)*.75,.3,1)*(.85+.16*h)
im=np.clip(col*sh[...,None]*1.15,0,1)**(1/2.2);im[~v]=(.055,.075,.10)
im=Image.fromarray(np.uint8(im*255));D=ImageDraw.Draw(im,'RGBA')
F=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',s)
xy=lambda x,z:((x-X0)*P,(z-Z0)*P)
S=json.load(open('datos/avion.json'))
for o,c in zip(S['captura'],((80,170,255),(255,200,60),(255,120,60),(90,230,130))):
    q=o.get('rect') or [o['x0'],o['z0'],o['x1'],o['z1']];D.rectangle([*xy(q[0],q[1]),*xy(q[2],q[3])],fill=c+(38,),outline=c+(255,),width=5)
    x,z=xy(q[0]+.95,q[1]+.95);D.ellipse([x-34,z-34,x+34,z+34],fill=c+(255,));D.text((x,z),'★' if o['id']=='D' else o['id'],font=F(42),fill=(0,0,0),anchor='mm')
for e,c in (('A',(80,150,255)),('B',(90,230,130))):
    for q in S['equipos'][e]['puntos']:
        q=q if isinstance(q,list) else [q['x'],q['z']];x,z=xy(q[0],q[1] if len(q)<3 else q[-1]);D.ellipse([x-13,z-13,x+13,z+13],fill=c+(255,),outline=(255,255,255),width=3)
out=Image.new('RGB',(W,H+230),(14,19,26));out.paste(im,(0,110));D=ImageDraw.Draw(out)
for x,t,c in ((-28.0,'RAMPA · ATACANTES',(120,180,255)),(-11.4,'A · CARGA',(80,170,255)),(.9,'B · CENTRAL',(255,200,60)),(12.5,'C · ACCESO A CABINA',(255,120,60)),(27.6,'CABINA · DEFENSORES',(90,230,130))): D.text(((x-X0)*P,60),t,font=F(34),fill=c,anchor='mm')
a,b=(-31-X0)*P,(29-X0)*P;y=H+155;D.line([a,y,b,y],fill=(120,180,255),width=6);D.polygon([(b+30,y),(b,y-17),(b,y+17)],fill=(120,180,255));D.text(((a+b)/2,y+38),'avance de los atacantes · 65 m de largo × 18 m de ancho',font=F(32),fill=(210,220,230),anchor='mm')
out.save(T+'/avion_plano.png');out.resize((1500,int(1500*out.height/out.width))).save(T+'/p_chico.jpg')

# montar.py plan.txt salida.mp4   (desde la carpeta de las tomas) — plan: «toma desde hasta [crop=w:h:x:y] | TEXTO | subtítulo». Líneas con # = comentario; «golpe» al principio de la línea = cambio de capítulo. Toma NEGRO = placa de título.
import sys,subprocess,re,os
AQUI=os.path.dirname(os.path.abspath(__file__)); F=AQUI+'/../../systems/ui/fuentes/barlow_800.woff2'
W=[]; 
for l in open(sys.argv[1]):
    l=l.split('#')[0].strip()
    if not l: continue
    g=l.startswith('golpe '); l=l[6:] if g else l
    p=[x.strip() for x in l.split('|')]; q=p[0].split()
    W.append(dict(t=q[0],a=float(q[1]),b=float(q[2]),crop=q[3] if len(q)>3 else '',g=g,tx=p[1] if len(p)>1 else '',st=p[2] if len(p)>2 else ''))
os.makedirs('cl',exist_ok=True); t=0; hits=[]; L=[]; pr=[]
esc=lambda s:s.replace('\\','').replace(':','\\:').replace("'","’").replace('%','')
for i,w in enumerate(W):
    d=round((w['b']-w['a'])*30)/30
    if w['g']: hits.append('%.2f'%t)
    v=[]
    if w['crop']: v.append(w['crop'])
    v+=['scale=1280:720:flags=lanczos','fps=30','format=yuv420p']
    if w['tx']:
        al="alpha='if(lt(t,0.25),t/0.25,if(gt(t,%.2f),max(0,(%.2f-t)/0.3),1))'"%(min(d,3.4)-0.3,min(d,3.4))
        if w['t']=='M1': v.append("drawbox=x=0:y=540:w=1280:h=180:color=0x07090B@0.86:t=fill:enable='lt(t,3.4)'")
        v.append("drawtext=fontfile=%s:text='%s':fontsize=62:fontcolor=white:x=70:y=560:shadowcolor=black@0.75:shadowx=3:shadowy=3:%s"%(F,esc(w['tx']),al))
        if w['st']: v.append("drawtext=fontfile=%s:text='%s':fontsize=30:fontcolor=0xFFA62E:x=73:y=630:shadowcolor=black@0.8:shadowx=2:shadowy=2:%s"%(F,esc(w['st']),al))
    o='cl/%03d.mov'%i
    if w['t']=='NEGRO':
        fa="alpha='if(lt(t,0.35),t/0.35,if(gt(t,%.2f),max(0,(%.2f-t)/0.4),1))'"%(d-0.4,d)
        vv="drawtext=fontfile=%s:text='%s':fontsize=112:fontcolor=white:x=(w-tw)/2:y=275:%s,drawbox=x=540:y=402:w=200:h=4:color=0xFFA62E:t=fill,drawtext=fontfile=%s:text='%s':fontsize=34:fontcolor=0xFFA62E:x=(w-tw)/2:y=425:%s,format=yuv420p"%(F,esc(w['tx']),fa,F,esc(w['st']),fa)
        pr.append((['ffmpeg','-v','error','-y','-f','lavfi','-i','color=0x07090B:s=1280x720:r=30','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','%.3f'%d,'-vf',vv,'-c:v','libx264','-preset','veryfast','-crf','14','-c:a','pcm_s16le',o],o)); L.append("file '%s'"%os.path.basename(o)); t+=d; continue
    c=['ffmpeg','-v','error','-y','-ss','%.3f'%w['a'],'-t','%.3f'%d,'-i',w['t']+'.avi','-vf',','.join(v),'-af','aresample=48000,afade=t=in:d=0.03,afade=t=out:st=%.3f:d=0.05,apad'%(d-0.05),'-t','%.3f'%d,'-c:v','libx264','-preset','veryfast','-crf','14','-c:a','pcm_s16le',o]
    pr.append((c,o)); L.append("file '%s'"%os.path.basename(o)); t+=d
for c,o in pr: subprocess.run(c,check=True)
open('cl/l.txt','w').write('\n'.join(L)); print('dur',t,'golpes',hits)
subprocess.run(['python3',AQUI+'/musica.py','mp.wav','%.3f'%t,','.join(hits)],check=True)
subprocess.run(['ffmpeg','-v','error','-y','-f','concat','-i','cl/l.txt','-i','mp.wav','-filter_complex',
 "[0:a]acompressor=threshold=-24dB:ratio=3:attack=5:release=120:makeup=2[j];[1:a]volume=%s[m];[j][m]amix=inputs=2:normalize=0,loudnorm=I=-15:TP=-2:LRA=14,aresample=48000[a];[0:v]fade=t=in:d=0.6,fade=t=out:st=%.2f:d=1.0[v]"%(os.environ.get('MUS','0.55'),t-1.0),
 '-map','[v]','-map','[a]','-c:v','libx264','-preset','medium','-crf','22','-maxrate','3500k','-bufsize','7M','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',sys.argv[2]],check=True)

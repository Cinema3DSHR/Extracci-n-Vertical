import json,base64,urllib.request,sys,os,subprocess
V='ZmOvXLYy49UISWCUznMW'; D=os.path.dirname(os.path.abspath(__file__))
P={ # unidades sueltas y frases, de donde salen las tres maneras
 'silabas':'[low, gruff] Vi. Gi. La. Puer. Ta. Del. Ban. Co. He. Vis. To. Al. Guien. En. Es. Ca. Le. Ra.',
 'palabras':'[low, gruff] Vigila. La. Puerta. Del. Banco. He. Visto. A. Alguien. En. Escalera.',
 'trozos':'[low, gruff] Vigila la puerta, y calla. Queda uno en la escalera. He visto a alguien, ahí abajo. Nadie sale del banco.',
 'entera':'[low, gruff] Vigila la puerta del banco. He visto a alguien en la escalera.'}
g=0
for k,t in P.items():
    if os.path.exists(f'{D}/{k}.json'): continue
    r=urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{V}/with-timestamps?output_format=mp3_44100_128',json.dumps({'text':t,'model_id':'eleven_v3','language_code':'es','voice_settings':{'stability':0.5}}).encode(),{'Content-Type':'application/json','xi-api-key':'x'})
    q=urllib.request.urlopen(r,timeout=90); d=json.load(q); c=int(q.headers.get('character-cost') or 0); g+=c
    open(f'{D}/{k}.mp3','wb').write(base64.b64decode(d.pop('audio_base64'))); json.dump(d,open(f'{D}/{k}.json','w')); print(k,c,len(t),flush=True)
print('GASTO',g)

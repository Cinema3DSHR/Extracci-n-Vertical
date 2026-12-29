import json,sys
for f in sys.argv[1:]:
    n=[];ev=[]
    for l in open(f):
        try:d=json.loads(l)
        except: continue
        (ev if 'ev' in d else n).append(d)
    if not n: continue
    T=n[-1]['t']; fi=sum(d['f'] for d in n)/10; ve=sum(d['ve'] for d in n)/10
    s=''
    for i in range(0,len(n),10):
        c=n[i:i+10]
        s+= 'X' if not c[-1]['vivo'] else 'F' if any(d['f'] for d in c) else 'v' if any(d['ve'] for d in c) else 'L' if any(d['man'] for d in c) else 'P' if any(d.get('pastel') for d in c) else 'c' if any(d['aso'] or d['cub'] or d['ln'] for d in c) else 'r' if c[0]['vel']>2.6 else '.'
    print(f.split('/')[-1],'T%.0f ve%.0f fuego%.0f bajas%d muertes%d dmin%.1f'%(T,ve,fi,sum(e['yo'] for e in ev),sum(e['caigo'] for e in ev),min([d['d'] for d in n if d['ve']] or [99]))); print('   ',s)
    print('   ',' '.join('%.0f%s'%(e['t'],'+' if e['yo'] else 'X' if e['caigo'] else 'a') for e in ev if e['yo'] or e['caigo'] or e['act']))

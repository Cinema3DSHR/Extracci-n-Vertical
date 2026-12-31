import sys,json,subprocess
for f in sys.argv[1:]:
    q=subprocess.run(['curl','-sS','-m','60','-D','/dev/stderr','https://api.elevenlabs.io/v1/speech-to-text','-H','xi-api-key: x','-F','model_id=scribe_v1','-F','language_code=spa','-F',f'file=@{f}'],capture_output=True,text=True)
    c=[l for l in q.stderr.splitlines() if 'cost' in l.lower()]
    try: print(f,'→',json.loads(q.stdout)['text'],c)
    except Exception: print(f,q.stdout[:200])

import os,json,tempfile,subprocess,time,urllib.request,urllib.parse,signal
from pathlib import Path
from archive import Archive,normalize
def get(path):
    with urllib.request.urlopen(base+path,timeout=4) as r:return r.read()
def js(path):return json.loads(get(path))
with tempfile.TemporaryDirectory() as d:
    # Old schema & old messages must remain after upgrade.
    a=Archive(d);a.add([normalize(dict(id='old',category='GUILD',channel='Guild',author='Kamdar',message='Old message'))],'Previous');a.db.close()
    port=18765;base=f'http://127.0.0.1:{port}'
    proc=subprocess.Popen(['python3','archive.py','--out',d,'--port',str(port),'--no-browser'],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    try:
        for i in range(60):
            try:
                h=js('/health')
                if h['version']=='1.5.0':break
            except Exception:time.sleep(.05)
        else:raise RuntimeError('No server')
        assert 'Vlastní skupiny'.encode() in get('/')
        v=js('/api/poll?after=0');assert v['status']['count']==1 and v['rows'][0]['id']=='old'
        token=v['status']['token']
        data='KCA1\n'+'\n'.join(json.dumps(dict(id=f'i{x}',time='2026-12-27 00:31:00',category='GUILD',channel='Guild',author='Kamdar',message='Hello '+str(x))) for x in range(1100))
        req=urllib.request.Request(base+'/api/export',data=json.dumps({'text':data}).encode(),headers={'Content-Type':'application/json','X-KCA-Token':token})
        with urllib.request.urlopen(req,timeout=4) as resp:assert json.load(resp)['added']==1100
        v=js('/api/poll?after=0');assert len(v['rows'])==1000 and v['more']
        v2=js('/api/poll?after='+str(v['rows'][-1]['seq']));assert len(v2['rows'])==101 and not v2['more']
        assert js('/api/poll?after=500&archive=invalid')['reset']
        for i in range(30):
            if not js('/api/status')['exportPending']:break
            time.sleep(.15)
        assert not js('/api/status')['exportPending']
        assert b'Hello 1099' in get('/Archiv.txt')
        assert 'Hello 1099' in (Path(d)/'Archiv.html').read_text(encoding='utf-8')
        print('HTTP live polling, 1100-row burst, pagination, migration, async TXT/HTML all OK.')
    finally:
        proc.send_signal(signal.SIGINT)
        try:proc.communicate(timeout=6)
        except subprocess.TimeoutExpired:proc.kill();proc.communicate()

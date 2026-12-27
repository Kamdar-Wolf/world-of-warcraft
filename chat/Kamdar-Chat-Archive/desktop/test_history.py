import os,json,tempfile,subprocess,time,urllib.request,signal,sys,sqlite3
from pathlib import Path
from archive import Archive,normalize,import_history
with tempfile.TemporaryDirectory() as t:
    root=Path(t); old=root/'old';old.mkdir()
    with sqlite3.connect(old/'archive.sqlite3') as db:
        db.execute('CREATE TABLE chat(seq INTEGER PRIMARY KEY AUTOINCREMENT,id TEXT UNIQUE NOT NULL,data TEXT NOT NULL)')
        db.executemany('INSERT INTO chat(id,data) VALUES (?,?)',[(f'r{i}',json.dumps(dict(id=f'r{i}',time='2026-12-27 00:01:00',category='GUILD',channel='Guild',author='Kamdar',message=f'Historie {i}'))) for i in range(2305)])
    out=root/'stable';a=Archive(out)
    assert import_history(a,old)==2305 and import_history(a,old)==0
    a.snapshot();identity=a.archive_id;a.db.close()
    env=dict(os.environ,KCA_ARCHIVE_DIR=str(out))
    base='http://127.0.0.1:18766/'
    def get(path):
        with urllib.request.urlopen(base+path,timeout=4) as r:return r.read()
    def js(path):return json.loads(get(path))
    def start():
        proc=subprocess.Popen([sys.executable,'archive.py','--port','18766','--no-browser'],env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
        for i in range(80):
            try:
                if js('health')['ok']:return proc
            except Exception:time.sleep(.05)
        proc.kill();raise AssertionError('No server')
    def stop(p):
        p.send_signal(signal.SIGINT);p.communicate(timeout=10)
    p=start()
    try:
        assert b'chatOnlyMenu' in get('chat?panel=1')
        after=0;rows=[]
        while True:
            d=js(f'api/poll?after={after}&archive={identity}');rows.extend(d['rows']);after=rows[-1]['seq']
            if not d['more']:break
        assert len(rows)==2305 and rows[0]['id']=='r0' and rows[-1]['id']=='r2304'
        assert d['status']['archiveId']==identity
        assert js('api/poll?after=999999')['reset']
        assert len(get('Archiv.jsonl').decode().splitlines())==2306
        assert 'Historie 2304' in (out/'Archiv.html').read_text()
        token=d['status']['token'];r=urllib.request.Request(base+'api/export',data=json.dumps({'text':'KCA1\n'+json.dumps(dict(id='new',category='PARTY',channel='Party',message='Po importu'))}).encode(),headers={'X-KCA-Token':token,'Content-Type':'application/json'})
        with urllib.request.urlopen(r) as x:assert json.load(x)['added']==1
    finally:stop(p)
    p=start()
    try:
        d=js(f'api/poll?after={after}&archive={identity}')
        assert len(d['rows'])==1 and d['rows'][0]['id']=='new' and d['status']['count']==2306
    finally:stop(p)
    a=Archive(root/'restored');assert import_history(a,out/'Archiv.html')==2306;assert import_history(a,out/'Archiv.jsonl')==0;a.db.close()
print('Legacy SQLite migration, stable location, 2305 messages, restart, incremental polling, HTML/JSONL restore and deduplication OK.')

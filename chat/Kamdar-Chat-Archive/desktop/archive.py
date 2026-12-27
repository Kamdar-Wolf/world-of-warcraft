"""Kamdar Chat Archive 1.5.0. Python 3.9+, only standard library."""
import argparse, datetime as dt, hashlib, html, json, os, re, secrets, sqlite3, threading, time, webbrowser, logging, traceback, sys
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs

BASE = Path(__file__).resolve().parent
PORT = 8765
LEGACY = BASE / "Archiv"
DEFAULT_OUT = Path(os.environ.get("KCA_ARCHIVE_DIR") or (Path(os.environ.get("LOCALAPPDATA") or Path.home()/".local/share") / "Kamdar Chat Archive" / "Archiv"))
MAX_BODY = 12 * 1024 * 1024
HEX = re.compile(r'^#[0-9a-fA-F]{6}$')
WOWHEAD = 'https://www.wowhead.com/wotlk/item='
LINK = re.compile(r'\|H([^|]+)\|h(.*?)\|h', re.S)
TOKEN = re.compile(r'\|c([0-9a-fA-F]{8})|\|r|\|H([^|]+)\|h(.*?)\|h|\|T.*?\|t|\|A.*?\|a|\|\||\|n', re.S)
COLORS = {'SAY':'#ffffff','GUILD':'#40ff40','OFFICER':'#40c040','PARTY':'#aaaaff','PARTY_LEADER':'#76baff','YELL':'#ff5050','EMOTE':'#ff8040','TEXT_EMOTE':'#ff8040','WHISPER':'#ff80ff','WHISPER_INFORM':'#ff80ff','RAID':'#ff8040','RAID_LEADER':'#ff6030','RAID_WARNING':'#ff6030','BATTLEGROUND':'#ff8000','CHANNEL':'#ffc0c0','SYSTEM':'#ffff80','LOOT':'#40ff40','ACHIEVEMENT':'#ffff00','SKILL':'#8888ff'}
ALIASES = {'sys':'SYSTEM','ach':'ACHIEVEMENT','skill':'SKILL','g':'GUILD','o':'OFFICER','p':'PARTY','pl':'PARTY_LEADER','s':'SAY','y':'YELL','w':'WHISPER','r':'RAID','rl':'RAID_LEADER','rw':'RAID_WARNING','bg':'BATTLEGROUND','say':'SAY','guild':'GUILD','guild chat':'GUILD','officer':'OFFICER','officer chat':'OFFICER','party':'PARTY','party leader':'PARTY_LEADER','raid':'RAID','raid leader':'RAID_LEADER','raid warning':'RAID_WARNING','battleground':'BATTLEGROUND','battleground leader':'BATTLEGROUND_LEADER','yell':'YELL','emote':'EMOTE','whisper':'WHISPER','whisper inform':'WHISPER_INFORM','system':'SYSTEM','loot':'LOOT','item loot':'LOOT','skill-ups':'SKILL','achievement':'ACHIEVEMENT','guild achievement':'GUILD_ACHIEVEMENT','real id whisper':'BN_WHISPER','real id conversation':'BN_CONVERSATION','creature say':'MONSTER_SAY','creature yell':'MONSTER_YELL','boss emote':'RAID_BOSS_EMOTE','boss whisper':'RAID_BOSS_WHISPER'}
DATE = re.compile(r'^(?:(\d{4}-\d{2}-\d{2})|(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?)\s+(\d{1,2}:\d{2}:\d{2}(?:\.\d+)?)\s+(.*)$')
BRACKET = re.compile(r'^\[([^\]]+)\]\s*(.*)$')
AUTHOR = re.compile(r'^(?:\[([^\]]+)\]|([^:]{1,100})):\s*(.*)$', re.S)
GENERIC = re.compile(r'^(.*?)\s+(says|yells|whispers|emotes)(?:\s+to you)?:\s*(.*)$', re.I)
def now(): return dt.datetime.now().strftime('%Y-%m-%d %H:%M:%S')
def plain(s):
    def sub(m):
        return m.group(3) if m.group(2) is not None else '|' if m.group(0)=='||' else '\n' if m.group(0)=='|n' else ''
    return TOKEN.sub(sub, str(s))
def item_url(link):
    m=re.match(r'item:(\d+)(?::|$)',link)
    return WOWHEAD+str(int(m.group(1))) if m and int(m.group(1))>0 else ''
def txt_message(s):
    def sub(m):
        url=item_url(m.group(1)); return m.group(2)+(' ('+url+')' if url else '')
    return plain(LINK.sub(sub,s))
def normalize(row):
    keys=('id','time','category','channel','author','message','color','authorColor','character','realm','language','target','level')
    d={k:str(row.get(k,'') or '') for k in keys}
    if not d['id'] or len(d['id'])>500 or not d['message'] or len(d['message'])>65536: return None
    d['category']=d['category'].upper()[:80] or 'UNKNOWN'
    d['time']=d['time'][:80] or now()
    d['channel']=d['channel'][:180] or d['category']
    if d['category']=='CHANNEL': d['channel']=re.sub(r'^\d+\.\s*','',d['channel'])
    d['author']=plain(d['author'])[:180]
    d['level']=d['level'] if len(d['level'])<=3 and d['level'].isdigit() and 0<int(d['level'])<=100 else ''
    for k in ('color','authorColor'):
        if not HEX.fullmatch(d[k]): d[k]=''
    return d
def parse_author(s):
    m=re.match(r'^(?:\|c[0-9a-fA-F]{8})?\|Hplayer:[^|]+\|h(.*?)\|h(?:\|r)?\s*:\s*(.*)$',s,re.S)
    if m: return plain(m.group(1)).strip('[]'),m.group(2)
    m=AUTHOR.match(s)
    return (m.group(1) or m.group(2),m.group(3)) if m else None
def native_row(line,source,offset):
    line=line.rstrip('\r\n').lstrip('\ufeff')
    if not line.strip(): return None
    m=DATE.match(line)
    stamp=now(); body=line
    compact=re.match(r'^\[((?:\d{4}-\d{2}-\d{2} )?\d{1,2}:\d{2}:\d{2})\]\s*(.*)$',line)
    if compact:stamp=compact.group(1) if ' ' in compact.group(1) else dt.date.today().isoformat()+' '+compact.group(1);body=compact.group(2)
    if m:
        iso,month,day,year,clock,body=m.groups()
        if not iso:
            try: 
                y=int(year or dt.date.today().year)
                if y<100:y+=2000
                candidate=dt.date(y,int(month),int(day))
                if not year and candidate>dt.date.today()+dt.timedelta(days=2): candidate=candidate.replace(year=y-1)
                iso=candidate.isoformat()
            except ValueError: iso=dt.date.today().isoformat()
        stamp=iso+' '+clock
    cat='UNKNOWN'; chan='Ostatní / nerozpoznané'; author=''; msg=body
    # Look at a markup-free copy for labels, but keep original message text & item markup.
    # Typical Blizzard log: [Guild] [Player]: message or Player says: message.
    b=BRACKET.match(body)
    if b:
        label,rest=b.groups()
        clean=plain(label)
        mapped=ALIASES.get(clean.lower())
        if re.match(r'^\d+\.\s*',clean) or clean.lower().split(' - ')[0] in ('furry','zeta','world','general','czech','trade','localdefense','lookingforgroup'):
            cat='CHANNEL'; chan=re.sub(r'^\d+\.\s*','',clean)
        elif mapped: cat=mapped; chan=clean
        if cat!='UNKNOWN':
            a=parse_author(rest)
            if a: author,msg=a
            else: msg=rest
    if cat=='UNKNOWN':
        a=GENERIC.match(body)
        if a:
            author,verb,msg=a.groups(); cat={'says':'SAY','yells':'YELL','whispers':'WHISPER','emotes':'EMOTE'}[verb.lower()]; chan=cat.title()
        elif body.lower().startswith('to '):
            a=parse_author(body[3:])
            if a: author,msg=a; cat='WHISPER_INFORM'; chan='Whisper (sent)'
        else:
            # Alternate raw WoW chat type prefix.
            a=re.match(r'^(?:CHAT_MSG_)?([A-Z_]+)\s*[:\t]\s*(.*)$',body)
            if a and a.group(1) in set(COLORS)|set(ALIASES.values()):
                cat=a.group(1); chan=cat; msg=a.group(2)
                b=parse_author(msg)
                if b: author,msg=b
    level=''
    ma=re.match(r'^(\d{1,3}):(.+)$',author)
    if ma: level,author=ma.groups()
    return normalize(dict(level=level,id='native:'+hashlib.sha256((source+':'+str(offset)).encode()).hexdigest(),time=stamp,category=cat,channel=chan,author=author,message=msg))
def parse_export(text):
    rows=[]; errors=0
    for line in text.splitlines():
        if not line.strip() or line.strip()=='KCA1': continue
        try:
            row=normalize(json.loads(line))
            if row: rows.append(row)
            else: errors+=1
        except (ValueError,TypeError,AttributeError): errors+=1
    return rows,errors
def atomic(path,data):
    temp=path.with_suffix(path.suffix+'.tmp')
    temp.write_text(data,encoding='utf-8')
    os.replace(temp,path)
def embed_json(x):
    return json.dumps(x,ensure_ascii=False,separators=(',',':')).replace('&','\\u0026').replace('<','\\u003c').replace('>','\\u003e')
class Archive:
    def __init__(self,out):
        self.out=Path(out); self.out.mkdir(parents=True,exist_ok=True)
        self.lock=threading.RLock(); self.snapshot_lock=threading.Lock(); self.changed=threading.Event(); self.generation=0; self.saved_generation=-1; self.db=sqlite3.connect(self.out/'archive.sqlite3',check_same_thread=False)
        self.db.execute('PRAGMA journal_mode=WAL')
        self.db.execute('PRAGMA busy_timeout=5000')
        self.db.execute('CREATE TABLE IF NOT EXISTS chat (seq INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT UNIQUE NOT NULL, data TEXT NOT NULL)')
        self.db.execute('CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)')
        self.db.execute('INSERT OR IGNORE INTO meta VALUES (?,?)',('archive_id',secrets.token_hex(16)))
        self.archive_id=self.db.execute("SELECT value FROM meta WHERE key='archive_id'").fetchone()[0]
        self.db.commit()
        token_file=self.out/'.kca-token'
        if token_file.exists(): self.token=token_file.read_text(encoding='ascii').strip()
        else:
            self.token=secrets.token_urlsafe(24); token_file.write_text(self.token,encoding='ascii')
        self.template=(BASE/'viewer.html').read_text(encoding='utf-8')
        self.activity='Čekám na herní log nebo import'; self.updated=''; self.last_error=''
        self.bridge='Optický přenos není zapnutý.';self.bridge_connected=False;self.bridge_updated='';self.transport={}
        self.start_time=now()
        # Start serving immediately; export is generated by the worker.
        self.changed.set()
    def rows(self,after=0,limit=None):
        with self.lock:
            query='SELECT seq,data FROM chat WHERE seq>? ORDER BY seq'
            raw=self.db.execute(query+(' LIMIT ?' if limit else ''),(after,limit) if limit else (after,)).fetchall()
        return [dict(json.loads(data),seq=seq) for seq,data in raw]
    def snapshot(self):
        # Copy DB data under a short lock. HTML serialization and disk writes
        # deliberately happen AFTER releasing it, never on capture/HTTP workers.
        with self.snapshot_lock:
            with self.lock:
                generation=self.generation
                raw=self.db.execute('SELECT seq,data FROM chat ORDER BY seq').fetchall()
            rows=[dict(json.loads(data),seq=seq) for seq,data in raw]
            txt=''.join(f"[{r['time']}] [{r['channel']}] "+(r['author']+': ' if r['author'] else '')+txt_message(r['message'])+'\n' for r in rows)
            errors=[]
            for path,content in ((self.out/'Archiv.txt','\ufeff'+txt),(self.out/'Archiv.html',self.template.replace('__KCA_EMBEDDED_DATA__',embed_json(rows),1)),(self.out/'Archiv.jsonl','KCA1\n'+''.join(json.dumps(r,ensure_ascii=False)+'\n' for r in rows))):
                try:atomic(path,content)
                except OSError as e:errors.append(f'{path.name}: {e}')
            if errors:raise OSError('; '.join(errors))
            with self.lock:
                self.saved_generation=generation;self.last_error=''
                if self.generation==generation:self.changed.clear()
    def export_worker(self,stop):
        while not stop.is_set():
            if not self.changed.wait(.3):continue
            # Coalesce bursts. DB is authoritative; TXT/HTML may lag briefly.
            if stop.wait(.65):break
            try:self.snapshot()
            except Exception as e:
                with self.lock:self.last_error=f'Export se nepodařil: {e}'
                logging.warning('Export: %s',e)
                stop.wait(1)
    def add(self,rows,activity):
        with self.lock:
            added=0
            try:
                for row in rows:
                    if not row:continue
                    cur=self.db.execute('INSERT INTO chat(id,data) SELECT ?,? WHERE NOT EXISTS(SELECT 1 FROM chat WHERE id=?)',(row['id'],json.dumps(dict(row,source=row.get('source') or activity),ensure_ascii=False),row['id']))
                    added+=cur.rowcount
                self.db.commit()
            except Exception:
                self.db.rollback();raise
            if added:
                self.activity=activity;self.updated=now();self.generation+=1;self.changed.set()
            return added
    def set_bridge(self,description,connected,metrics=None):
        with self.lock:
            self.bridge=description;self.bridge_connected=connected;self.bridge_updated=now()
            if metrics is not None:self.transport=dict(metrics)
    def status(self):
        with self.lock:
            return dict(count=self.db.execute('SELECT COUNT(*) FROM chat').fetchone()[0],activity=self.activity,updated=self.updated,error=self.last_error,token=self.token,version='1.5.0',started=self.start_time,bridge=self.bridge,bridgeConnected=self.bridge_connected,bridgeUpdated=self.bridge_updated,transport=self.transport,exportPending=self.saved_generation!=self.generation,archiveId=self.archive_id,maxSeq=self.db.execute('SELECT COALESCE(MAX(seq),0) FROM chat').fetchone()[0],storage=str(self.out.resolve()))
def import_history(archive,path):
    path=Path(path).resolve()
    if path.is_dir():
        candidates=[path/'archive.sqlite3',path/'Archiv.jsonl',path/'Archiv.html',path/'Archiv.txt',path/'Archiv'/'archive.sqlite3',path/'Archiv'/'Archiv.jsonl',path/'Archiv'/'Archiv.html',path/'Archiv'/'Archiv.txt']
        path=next((x for x in candidates if x.is_file()),None)
        if path is None:raise ValueError('Ve složce není rozpoznaný archiv.')
    if path== (archive.out/'archive.sqlite3').resolve():return 0
    count=0
    if path.suffix.lower() in ('.sqlite3','.sqlite','.db'):
        src=sqlite3.connect(path.as_uri()+'?mode=ro',uri=True)
        try:
            cursor=src.execute('SELECT data FROM chat ORDER BY seq')
            while True:
                batch=cursor.fetchmany(1000)
                if not batch:break
                rows=[]
                for (raw,) in batch:
                    obj=json.loads(raw);row=normalize(obj)
                    if row:
                        row['source']=obj.get('source','Import historie');rows.append(row)
                count+=archive.add(rows,'Import historie')
        finally:src.close()
        return count
    text=path.read_text(encoding='utf-8-sig')
    if path.suffix.lower() in ('.html','.htm'):
        match=re.search(r'<script\b[^>]*\bid=["\']data["\'][^>]*>(.*?)</script\s*>',text,re.I|re.S)
        if not match:raise ValueError('HTML neobsahuje data KCA.')
        rows=[normalize(x) for x in json.loads(match.group(1))]
    elif text.lstrip().startswith(('KCA1','{')):
        rows,errors=parse_export(text)
        if errors:print('Chybné řádky:',errors,flush=True)
    else:
        source='import:'+hashlib.sha256(text.encode()).hexdigest()
        rows=[native_row(line,source,i) for i,line in enumerate(text.splitlines())]
    for i in range(0,len(rows),1000):count+=archive.add(rows[i:i+1000],'Import historie')
    return count

def watch(path,archive,stop):
    offset=0; signature=None
    while not stop.wait(1.0):
        try:
            with open(path,'rb') as f:
                head=f.readline(65536)
                if not head.endswith(b'\n'): continue
                # File first line identity permits import resumption without duplicates.
                ident=hashlib.sha256(head).hexdigest()
                f.seek(0,2); size=f.tell()
                if signature!=ident or size<offset: signature=ident; offset=0
                f.seek(offset); data=f.read(512*1024)
                end=data.rfind(b'\n')
                if end<0: continue
                records=[]; cursor=offset
                for part in data[:end+1].splitlines(keepends=True):
                    row=native_row(part.decode('utf-8','replace'),f'local:{path}:{ident}',cursor)
                    if row: records.append(row)
                    cursor+=len(part)
                archive.add(records,'Lokální klient – WoWChatLog.txt')
                offset+=end+1
        except (OSError,ValueError) as e:
            with archive.lock: archive.activity=f'Čekám na log: {e}'
def serve(archive,port,log=None,open_browser=True,optical=False):
    last_ui_log=[0.0]
    class Handler(BaseHTTPRequestHandler):
        def log_message(self,fmt,*args):
            if self.path.split('?')[0] not in ('/api/status','/api/rows','/api/poll'):logging.info('HTTP '+fmt,*args)
            elif time.monotonic()-last_ui_log[0]>30:
                last_ui_log[0]=time.monotonic();logging.info('HTTP UI '+fmt,*args)
        def ok_host(self): return self.headers.get('Host','') in (f'127.0.0.1:{port}',f'localhost:{port}')
        def send_data(self,data,code=200,typ='application/json; charset=utf-8'):
            if not isinstance(data,bytes): data=json.dumps(data,ensure_ascii=False).encode()
            self.send_response(code); self.send_header('Content-Type',typ); self.send_header('Content-Length',str(len(data)))
            self.send_header('Connection','close'); self.close_connection=True
            self.send_header('Cache-Control','no-store, max-age=0'); self.send_header('X-Content-Type-Options','nosniff'); self.send_header('Referrer-Policy','no-referrer'); self.end_headers()
            try:self.wfile.write(data)
            except (BrokenPipeError,ConnectionResetError,ConnectionAbortedError): pass
        def do_GET(self):
            if not self.ok_host() or self.headers.get('Sec-Fetch-Site')=='cross-site': return self.send_data({'error':'Host'},403)
            parsed=urlsplit(self.path);route=parsed.path;query=parse_qs(parsed.query)
            if route in ('/','/chat','/Archiv.html'):
                # Always serve the current UI even if an offline file is locked.
                data=archive.template.replace('__KCA_EMBEDDED_DATA__','[]',1).encode('utf-8')
                return self.send_data(data,typ='text/html; charset=utf-8')
            if route=='/Archiv.jsonl':
                rows=archive.rows();return self.send_data(('KCA1\n'+''.join(json.dumps(r,ensure_ascii=False)+'\n' for r in rows)).encode(),typ='text/plain; charset=utf-8')
            if route=='/Archiv.txt':
                try:data=(archive.out/'Archiv.txt').read_bytes()
                except OSError:return self.send_data(b'Archiv TXT se pripravuje nebo je uzamcen.',503,'text/plain; charset=utf-8')
                return self.send_data(data,typ='text/plain; charset=utf-8')
            if route=='/api/status': return self.send_data(archive.status())
            if route=='/health':return self.send_data({'ok':True,'version':'1.5.0','port':port,'started':archive.start_time})
            if route=='/api/poll':
                try:after=max(0,int(query.get('after',['0'])[0]))
                except ValueError:after=0
                with archive.lock:
                    state=archive.status()
                    reset=bool((query.get('archive',[''])[0] and query['archive'][0]!=state['archiveId']) or after>state['maxSeq'])
                    batch=archive.rows(0 if reset else after,1001)
                return self.send_data({'status':state,'rows':batch[:1000],'more':len(batch)>1000,'reset':reset})
            if route=='/api/rows':
                try: after=max(0,int(query.get('after',['0'])[0]))
                except ValueError: after=0
                return self.send_data({'rows':archive.rows(after)})
            return self.send_data({'error':'Not found'},404)
        def do_POST(self):
            if not self.ok_host() or self.headers.get('Sec-Fetch-Site')=='cross-site': return self.send_data({'error':'Host'},403)
            if not secrets.compare_digest(self.headers.get('X-KCA-Token',''),archive.token): return self.send_data({'error':'Neplatný token'},403)
            try:
                n=int(self.headers.get('Content-Length','0'))
                if n<=0 or n>MAX_BODY: return self.send_data({'error':'Velikost importu'},413)
                d=json.loads(self.rfile.read(n))
                if not isinstance(d,dict): raise ValueError('Formát')
                if self.path=='/api/log':
                    source=str(d['source'])[:400]; entries=d['lines']
                    if not isinstance(entries,list) or len(entries)>6000: raise ValueError('Příliš mnoho řádků')
                    rows=[native_row(str(e['text'])[:65536],source,int(e['offset'])) for e in entries]
                    errors=0; activity='LastHaven – průběžný log' if source.startswith('web:') else 'Import herního logu'
                elif self.path=='/api/export':
                    rows,errors=parse_export(str(d['text'])); activity='Ruční export z addonu'
                elif self.path=='/api/importlog':
                    content=str(d['text']); src='import:'+hashlib.sha256(content.encode()).hexdigest()
                    rows=[native_row(line,src,i) for i,line in enumerate(content.splitlines())]; errors=0; activity='Ruční import TXT'
                else: return self.send_data({'error':'Not found'},404)
                added=archive.add(rows,activity)
                return self.send_data({'added':added,'errors':errors,'count':archive.status()['count']})
            except (ValueError,TypeError,KeyError,AttributeError,OverflowError,OSError) as e:
                logging.warning('Import error: %s',e)
                return self.send_data({'error':str(e)},400)
    class Server(ThreadingHTTPServer):
        def handle_error(self,request,client_address):logging.exception('HTTP handler error')
    server=Server(('127.0.0.1',port),Handler); stop=threading.Event()
    server.daemon_threads=True
    exporter=threading.Thread(target=archive.export_worker,args=(stop,),daemon=True);exporter.start()
    capture=None
    if optical:
        from optical import watch_optical
        capture=threading.Thread(target=watch_optical,args=(archive,stop,normalize),daemon=True);capture.start()
    if log: threading.Thread(target=watch,args=(Path(log).resolve(),archive,stop),daemon=True).start()
    url=f'http://127.0.0.1:{port}/'; print(f'Kamdar Chat Archive 1.5.0\n{url}\nTest serveru: {url}health\nVýstupy: {archive.out}\nOptický přenos: {optical}\nOkno ponech otevřené. Ukončení: Ctrl+C',flush=True)
    logging.info('Server started %s optical=%s',url,optical)
    if open_browser: threading.Timer(.3,lambda:webbrowser.open(url)).start()
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally:
        stop.set(); server.server_close()
        if capture:capture.join(4)
        exporter.join(4)
        try:archive.snapshot()
        except Exception:logging.exception('Final export')
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--out',default=str(DEFAULT_OUT));p.add_argument('--import-history',type=Path,help='Starý archiv: složka, SQLite, JSONL, HTML nebo TXT');p.add_argument('--log',help='Cesta k Logs/WoWChatLog.txt (klasický klient)')
    p.add_argument('--port',type=int,default=PORT);p.add_argument('--optical',action='store_true',help='Lokální dekódování viditelného KCA pruhu (Windows).')
    p.add_argument('--no-browser',action='store_true'); a=p.parse_args()
    out=Path(a.out);out.mkdir(parents=True,exist_ok=True)
    logging.basicConfig(filename=out/'KCA-diagnostika.log',level=logging.INFO,format='%(asctime)s %(levelname)s %(message)s',encoding='utf-8')
    try:
        archive=Archive(out)
        if a.import_history:
            print('Importováno:',import_history(archive,a.import_history),flush=True);archive.snapshot();archive.db.close()
        else:
            if out.resolve()==DEFAULT_OUT.resolve() and LEGACY.exists() and LEGACY.resolve()!=out.resolve():
                try:print('Převod staršího archivu:',import_history(archive,LEGACY),flush=True)
                except Exception as e:print('Starší archiv nelze převést:',e,flush=True);logging.exception('Legacy migration')
            serve(archive,a.port,a.log,not a.no_browser,a.optical)
    except Exception as e:
        logging.exception("Fatal server error")
        print(f"CHYBA: {e}\nDiagnostika: {out/'KCA-diagnostika.log'}",file=sys.stderr,flush=True)
        sys.exit(1)

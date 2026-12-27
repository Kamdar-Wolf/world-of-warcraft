"""Local optical transport. Screenshots remain in RAM; only checksummed KCA rows are returned."""
import ctypes as C
import ctypes.wintypes as WT
import json, logging, os, re, struct, time, threading, queue
from collections import OrderedDict

W,H=48,16
CAPACITY=268
HEADER=struct.Struct(">4sIIHHHH")
MARK=(5,3,6,2,4,1)
MARK2=(2,4,1,5,3,6)
# Locate a run of eight or more identical RGB pixels. The first calibration
# band is magenta, but may be intentionally dark and desaturated.
LOCATOR=re.compile(rb'([\x15-\xff][\x00-\xa0][\x15-\xff])(?:.\1){7,}',re.DOTALL)

def checksum(data):
    h=0
    for b in data:h=(h*31+b)%65521
    return h
def code(pixels,width,height,x,y):
    if not (0<=x<width and 0<=y<height):return -1
    i=(y*width+x)*4
    b,g,r=pixels[i:i+3]
    return (4 if r>=128 else 0)|(2 if g>=128 else 0)|(1 if b>=128 else 0)
def try_marker(pixels,width,height,x,y):
    if not (0<=x<width and 0<=y<height):return None
    bi=(y*width+x)*4
    b,g,r=pixels[bi:bi+3]
    hi=(r+b)/2;lo=g
    # Calibrate the bit threshold from the actual displayed colors, so dimmed
    # profiles, UI gamma and the original high-contrast profile all decode.
    if hi-lo<18 or abs(r-b)>max(12,hi*.18):return None
    threshold=(hi+lo)/2
    def p(x,y):
        if not (0<=x<width and 0<=y<height):return -1
        i=(y*width+x)*4
        bb,gg,rr=pixels[i:i+3]
        return (4 if rr>=threshold else 0)|(2 if gg>=threshold else 0)|(1 if bb>=threshold else 0)
    if p(x,y)!=5:return None
    # Seek the beginning of a magenta stripe. Six equal color bands identify the strip.
    left=x
    while left>0 and x-left<180 and p(left-1,y)==5:left-=1
    pos=left;bands=[]
    for c in MARK:
        start=pos
        while pos<width and pos-start<180 and p(pos,y)==c:pos+=1
        n=pos-start
        if not 8<=n<=100:return None
        bands.append(n)
    if max(bands)-min(bands)>max(4,sum(bands)/6*.15):return None
    dx=sum(bands)/W
    if not 1.10<=dx<=12:return None
    border=round(left-dx/2)
    if border<0:return None
    # Locate top of the marker band at the middle of its first stripe.
    probe=int(left+dx*4)
    top=y
    while top>0 and y-top<20 and p(probe,top-1)==5:top-=1
    # A black/white border alternates per logical row, giving pixel-exact Y centers
    # even with fractional UI scale or Windows DPI.
    if p(border,top)!=0:return None
    centers=[]; yy=top
    for ri in range(H+2):
        c=7 if ri%2 else 0
        start=yy
        while yy<height and yy-start<20 and p(border,yy)==c:yy+=1
        n=yy-start
        if not max(1,int(dx)-2)<=n<=int(dx)+3:return None
        centers.append(start+(n-1)//2)
    edges=[left]
    for n in bands:edges.append(edges[-1]+n)
    for i,c in enumerate(MARK2):
        if p((edges[i]+edges[i+1])//2,centers[1])!=c:return None
    right=round(left+(W+.5)*dx-.5)
    if any(p(right,cy)!=(0 if ri%2 else 7) for ri,cy in enumerate(centers)):return None
    # Fractional UI scale can move cell boundaries by one physical pixel.
    # Try band-local and global X centers plus a few subpixel offsets. The
    # checksum, header and two marker rows prevent false positives.
    for bandlocal,offset in ((True,0),(False,0),(True,-.25),(True,.25),(False,-.25),(False,.25),(True,-.5),(True,.5),(False,-.5),(False,.5),(True,-.75),(True,.75)):
        xs=[]
        for xi in range(W):
            if bandlocal:
                band,slot=divmod(xi,8);at=edges[band]+(slot+.5)*bands[band]/8
            else:at=left+(xi+.5)*dx
            xs.append(int(at+offset))
        acc=bits=0;out=bytearray()
        for cy in centers[2:]:
            for px in xs:
                v=p(px,cy)
                if v<0:return None
                acc=(acc<<3)|v;bits+=3
                if bits>=8:
                    bits-=8;out.append((acc>>bits)&255);acc&=(1<<bits)-1
        if len(out)!=288 or out[:4]!=b'KCA2':continue
        magic,session,seq,part,total,n,chk=HEADER.unpack_from(out)
        if not 0<=part<total<=256 or n>CAPACITY or n<1:continue
        data=bytes(out[HEADER.size:HEADER.size+n])
        if checksum(bytes(out[:18])+data)!=chk:continue
        return (session,seq,part,total,data),(left,top,dx,yy)
    return None

def scan(pixels,width,height,preferred=None):
    if preferred:
        x,y=preferred
        v=try_marker(pixels,width,height,x,y)
        if v:return v
    # Search flat calibration bands first. With one-pixel micro rows we also
    # inspect the skipped scanlines. A tracked region is normally very small.
    for parity in (0,1):
        for y in range(parity,height,2):
            row=pixels[y*width*4:(y+1)*width*4]
            for m in LOCATOR.finditer(row):
                # If a match starts within a BGRA pixel, advance to the next
                # aligned pixel, still inside a repeated-color band.
                x=(m.start()+3)//4
                if x>=width:continue
                v=try_marker(pixels,width,height,x,y)
                if v:return v
    return None

class Decoder:
    def __init__(self):
        self.partial=OrderedDict();self.done=OrderedDict()
    def feed(self,packet):
        sess,seq,part,total,data=packet;key=(sess,seq)
        if key in self.done:return None
        chunks=self.partial.get(key)
        if chunks is None or chunks[0]!=total:chunks=(total,{})
        chunks[1][part]=data;self.partial[key]=chunks;self.partial.move_to_end(key)
        while len(self.partial)>4096:self.partial.popitem(last=False)
        if len(chunks[1])!=total:return None
        raw=b''.join(chunks[1][i] for i in range(total))
        try:row=json.loads(raw.decode('utf-8'))
        except (ValueError,UnicodeError):return None
        if not isinstance(row,dict):return None
        if row.get('kca')=='row3':
            keys={'i':'id','t':'time','c':'category','h':'channel','a':'author','m':'message','o':'color','u':'authorColor','p':'character','r':'realm','l':'language','g':'target','v':'level'}
            row={v:row.get(k,'') for k,v in keys.items()}
        del self.partial[key];self.done[key]=True
        while len(self.done)>4096:self.done.popitem(last=False)
        return row

class WinCapture:
    def __init__(self):
        if os.name!="nt":raise OSError("Optický přenos vyžaduje Windows.")
        u=C.WinDLL('user32',use_last_error=True);g=C.WinDLL('gdi32',use_last_error=True)
        self.u,self.g=u,g
        try:u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
        except (AttributeError,OSError):
            try:u.SetProcessDPIAware()
            except AttributeError:pass
        def proto(lib,name,restype,*args):
            f=getattr(lib,name);f.restype=restype;f.argtypes=args;return f
        HND=C.c_void_p;I=C.c_int;D=WT.DWORD
        proto(u,'GetDC',HND,HND);proto(u,'ReleaseDC',I,HND,HND)
        proto(u,'GetSystemMetrics',I,I)
        proto(g,'CreateCompatibleDC',HND,HND);proto(g,'DeleteDC',WT.BOOL,HND)
        proto(g,'CreateCompatibleBitmap',HND,HND,I,I)
        proto(g,'SelectObject',HND,HND,HND);proto(g,'DeleteObject',WT.BOOL,HND)
        proto(g,'BitBlt',WT.BOOL,HND,I,I,I,I,HND,I,I,D)
        proto(g,'GetDIBits',I,HND,HND,WT.UINT,WT.UINT,HND,HND,WT.UINT)
        class BIH(C.Structure):
            _fields_=[('size',D),('width',C.c_long),('height',C.c_long),('planes',WT.WORD),('bitCount',WT.WORD),('compression',D),('sizeImage',D),('xppm',C.c_long),('yppm',C.c_long),('clrUsed',D),('clrImportant',D)]
        self.BIH=BIH
    def bounds(self):
        return tuple(self.u.GetSystemMetrics(k) for k in (76,77,78,79))
    def grab(self,rect=None):
        x,y,w,h=rect or self.bounds()
        if w<1 or h<1 or w*h>60_000_000:raise OSError("Nepodporovaná velikost plochy.")
        u,g=self.u,self.g
        dc=u.GetDC(None);mem=bmp=old=None
        if not dc:raise OSError("GetDC selhalo.")
        try:
            mem=g.CreateCompatibleDC(dc);bmp=g.CreateCompatibleBitmap(dc,w,h)
            if not mem or not bmp:raise OSError("GDI alokace selhala.")
            old=g.SelectObject(mem,bmp)
            if not g.BitBlt(mem,0,0,w,h,dc,x,y,0x40CC0020):raise OSError("BitBlt selhalo.")
            g.SelectObject(mem,old);old=None
            info=self.BIH();info.size=C.sizeof(info);info.width=w;info.height=-h;info.planes=1;info.bitCount=32;info.compression=0
            buf=C.create_string_buffer(w*h*4)
            if g.GetDIBits(mem,bmp,0,h,buf,C.byref(info),0)!=h:raise OSError("GetDIBits selhalo.")
            return buf.raw,w,h,x,y
        finally:
            if old and mem:g.SelectObject(mem,old)
            if bmp:g.DeleteObject(bmp)
            if mem:g.DeleteDC(mem)
            u.ReleaseDC(None,dc)

def search_regions(bounds):
    # Fast corner probes (default position is bottom left), followed by an
    # overlapping tiled sweep. Avoid scanning the entire desktop in one GIL-
    # intensive pass, particularly on 4K / multi-monitor workstations.
    x,y,w,h=bounds; rw=min(640,w);rh=min(320,h)
    seen=set()
    def offsets(size,span,step):
        return sorted(set(list(range(0,max(1,size-span+1),step))+[max(0,size-span)]))
    candidates=[(x,y+h-rh,rw,rh),(x,y,rw,rh),(x+w-rw,y+h-rh,rw,rh),(x+w-rw,y,rw,rh)]
    candidates.extend((x+xx,y+yy,rw,rh) for yy in reversed(offsets(h,rh,max(1,rh-140))) for xx in offsets(w,rw,max(1,rw-310)))
    for r in candidates:
        if r not in seen:seen.add(r);yield r

def watch_optical(archive,stop,normalize):
    if os.name!='nt':
        archive.set_bridge('Optický přenos: vyžaduje Windows.',False);return
    try:cap=WinCapture()
    except Exception as e:
        archive.set_bridge('Optický přenos nelze inicializovat: '+str(e),False);return
    dec=Decoder();rect=None;preferred=None;misses=0;last=0;last_status=0
    metrics={'packets':0,'messages':0,'partial':0,'pending':None,'retry':None,'gameCount':None,'writeQueue':0,'lastMessage':'','heartbeatAt':''}
    incoming=queue.Queue();writer_stop=threading.Event()
    def writer():
        batch=[]
        while not writer_stop.is_set() or not incoming.empty() or batch:
            if not batch:
                try:batch.append(incoming.get(timeout=.1))
                except queue.Empty:continue
            for _ in range(99-len(batch)):
                try:batch.append(incoming.get_nowait())
                except queue.Empty:break
            try:
                added=archive.add(batch,'LastHaven – optický přenos');batch.clear()
            except Exception:
                logging.exception('Optický zápis do databáze; opakuji')
                if writer_stop.wait(.5):break
    worker=threading.Thread(target=writer,daemon=True);worker.start()
    archive.set_bridge('Čekám na datový pruh /kca bridge mini.',False,metrics)
    bounds=None;regions=[];region_index=0;last_packet=None
    try:
        while not stop.wait(.055 if rect else .035):
            try:
                current=cap.bounds()
                if current!=bounds:
                    bounds=current;regions=list(search_regions(bounds));region_index=0;rect=None;preferred=None
                if not regions:continue
                probe=rect or regions[region_index%len(regions)]
                pixels,w,h,x,y=cap.grab(probe)
                result=scan(pixels,w,h,preferred if rect else None)
                if not result:
                    misses+=1
                    if rect and misses>=3:rect=None;preferred=None;misses=0;region_index=0
                    elif not rect:region_index=(region_index+1)%len(regions)
                    if time.monotonic()-last>3 and time.monotonic()-last_status>1:
                        metrics['writeQueue']=incoming.qsize();metrics['partial']=len(dec.partial)
                        archive.set_bridge('Pruh není čitelný – hledám jeho polohu. Odkryj hru nebo zkus /kca bridge bright.',False,metrics);last_status=time.monotonic()
                    continue
                misses=0;last=time.monotonic()
                packet,(left,top,dx,bottom)=result
                bx,by,bw,bh=bounds;pad=12
                xx=max(bx,x+left-int(dx)-pad);yy=max(by,y+top-pad)
                rr=min(bx+bw,x+left+int((W+2)*dx)+pad);bb=min(by+bh,y+bottom+int(dx)+pad)
                rect=(xx,yy,rr-xx,bb-yy);preferred=(x+left+int(dx*4)-xx,y+top-yy)
                if packet!=last_packet:
                    metrics['packets']+=1;last_packet=packet
                    row=dec.feed(packet)
                    if row and row.get('kca')=='heartbeat':
                        for key,source in (('pending','pending'),('retry','retry'),('gameCount','count')):
                            if isinstance(row.get(source),int):metrics[key]=row[source]
                        metrics['heartbeatAt']=time.strftime('%H:%M:%S')
                    elif row:
                        normalized=normalize(row)
                        if normalized:
                            incoming.put(normalized);metrics['messages']+=1
                            metrics['lastMessage']=time.strftime('%H:%M:%S')
                if last-last_status>.7:
                    metrics['partial']=len(dec.partial);metrics['writeQueue']=incoming.qsize()
                    archive.set_bridge('Optický přenos připojen – kontrolní součet OK.',True,metrics);last_status=last
            except Exception as e:
                rect=None;preferred=None;archive.set_bridge('Optický přenos: '+str(e),False,metrics)
                logging.exception("Optical capture");stop.wait(.5)
    finally:
        writer_stop.set();worker.join(3)

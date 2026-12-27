package cz.kamdar.chatarchive;
import java.nio.*;
import java.util.*;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;

/** KCA2 optical protocol. No screenshots, only checked packet bytes. */
public final class Optical {
    public interface Pixels { int width(); int height(); int rgb(int x,int y); }
    public static final int W=48,H=16,CAP=268;
    static final int[] MARK={5,3,6,2,4,1},MARK2={2,4,1,5,3,6};
    public static final class Packet {
        public final long session,serial; public final int part,total; public final byte[] data;
        Packet(long s,long q,int p,int t,byte[] d){session=s;serial=q;part=p;total=t;data=d;}
        public String key(){return session+":"+serial;}
    }
    public static final class Found {
        public final Packet packet;public final int x,y;public final double dx;
        Found(Packet p,int x,int y,double dx){packet=p;this.x=x;this.y=y;this.dx=dx;}
    }
    public static int checksum(byte[] a,int start,int len,int h){for(int i=start;i<start+len;i++)h=(h*31+(a[i]&255))%65521;return h;}
    public static Packet parse(byte[] a){
        if(a.length!=288||a[0]!='K'||a[1]!='C'||a[2]!='A'||a[3]!='2')return null;
        ByteBuffer b=ByteBuffer.wrap(a).order(ByteOrder.BIG_ENDIAN);b.position(4);
        long session=b.getInt()&0xffffffffL,seq=b.getInt()&0xffffffffL;
        int part=b.getShort()&65535,total=b.getShort()&65535,n=b.getShort()&65535,chk=b.getShort()&65535;
        if(total<1||total>256||part>=total||n<1||n>CAP)return null;
        if(checksum(a,20,n,checksum(a,0,18,0))!=chk)return null;
        return new Packet(session,seq,part,total,Arrays.copyOfRange(a,20,20+n));
    }
    static boolean magenta(int rgb){
        int r=(rgb>>16)&255,g=(rgb>>8)&255,b=rgb&255;
        double hi=(r+b)/2.;
        return hi-g>=18&&Math.abs(r-b)<=Math.max(12,hi*.18);
    }
    static int p(Pixels a,int x,int y,double th){
        if(x<0||y<0||x>=a.width()||y>=a.height())return -1;
        int rgb=a.rgb(x,y);
        return (((rgb>>16)&255)>=th?4:0)|(((rgb>>8)&255)>=th?2:0)|((rgb&255)>=th?1:0);
    }
    public static Found marker(Pixels a,int x,int y){
        if(x<0||y<0||x>=a.width()||y>=a.height())return null;
        int rgb=a.rgb(x,y),r=(rgb>>16)&255,g=(rgb>>8)&255,b=rgb&255;
        if(!magenta(rgb))return null;
        double th=((r+b)/2.+g)/2.;
        if(p(a,x,y,th)!=5)return null;
        int left=x;
        while(left>0&&x-left<180&&p(a,left-1,y,th)==5)left--;
        int pos=left,sum=0,min=999,max=0;int[] bands=new int[6],edges=new int[7];edges[0]=left;
        for(int i=0;i<6;i++){
            int start=pos;
            while(pos<a.width()&&pos-start<180&&p(a,pos,y,th)==MARK[i])pos++;
            int n=pos-start;if(n<8||n>100)return null;bands[i]=n;edges[i+1]=pos;sum+=n;min=Math.min(min,n);max=Math.max(max,n);
        }
        if(max-min>Math.max(4,sum/6.*.15))return null;
        double dx=sum/48.;if(dx<1.10||dx>12)return null;
        int border=(int)Math.round(left-dx/2),probe=(int)(left+dx*4),top=y;
        if(border<0)return null;
        while(top>0&&y-top<20&&p(a,probe,top-1,th)==5)top--;
        if(p(a,border,top,th)!=0)return null;
        int[] centers=new int[H+2];int yy=top;
        for(int i=0;i<centers.length;i++){
            int c=i%2==0?0:7,start=yy;
            while(yy<a.height()&&yy-start<20&&p(a,border,yy,th)==c)yy++;
            int n=yy-start;if(n<Math.max(1,(int)dx-2)||n>(int)dx+3)return null;
            centers[i]=start+(n-1)/2;
        }
        for(int i=0;i<6;i++)if(p(a,(edges[i]+edges[i+1])/2,centers[1],th)!=MARK2[i])return null;
        int right=(int)Math.round(left+(W+.5)*dx-.5);
        for(int i=0;i<centers.length;i++)if(p(a,right,centers[i],th)!=(i%2==0?7:0))return null;
        double[] shifts={0,-.25,.25,-.5,.5,-.75,.75};
        for(double shift:shifts)for(int mode=0;mode<2;mode++){
            int[] xs=new int[W];
            for(int i=0;i<W;i++){int band=i/8,slot=i%8;double at=mode==0?edges[band]+(slot+.5)*bands[band]/8.:left+(i+.5)*dx;xs[i]=(int)(at+shift);}
            byte[] out=new byte[288];int acc=0,bits=0,j=0;
            for(int ri=2;ri<centers.length;ri++)for(int px:xs){
                int code=p(a,px,centers[ri],th);if(code<0)return null;
                acc=(acc<<3)|code;bits+=3;if(bits>=8){bits-=8;out[j++]=(byte)(acc>>bits);acc&=(1<<bits)-1;}
            }
            Packet packet=parse(out);if(packet!=null)return new Found(packet,probe,top,dx);
        }
        return null;
    }
    public static final class Locator {
        int px=-1,py=-1,misses=0,index=0,width=0,height=0;List<int[]> rois=new ArrayList<>();
        void reset(int w,int h){
            width=w;height=h;px=py=-1;index=misses=0;rois.clear();
            int rw=Math.min(w,640),rh=Math.min(h,320);
            add(0,h-rh,rw,rh);add(0,0,rw,rh);add(w-rw,h-rh,rw,rh);add(w-rw,0,rw,rh);
            int sx=Math.max(1,rw-310),sy=Math.max(1,rh-140);
            for(int y=h-rh;;y=Math.max(0,y-sy)){for(int x=0;;x=Math.min(w-rw,x+sx)){add(x,y,rw,rh);if(x==w-rw)break;}if(y==0)break;}
        }
        void add(int x,int y,int w,int h){for(int[] a:rois)if(a[0]==x&&a[1]==y)return;rois.add(new int[]{x,y,w,h});}
        public Found find(Pixels a){
            if(a.width()!=width||a.height()!=height||rois.isEmpty())reset(a.width(),a.height());
            if(px>=0){
                Found f=marker(a,px,py);
                if(f!=null){misses=0;return f;}
                if(++misses<3)return null;
                px=py=-1;index=0;
            }
            // One small region per frame; do not make a whole 4K bitmap copy.
            int[] z=rois.get(index++%rois.size());
            for(int parity=0;parity<2;parity++)for(int y=z[1]+parity;y<z[1]+z[3];y+=2){
                for(int x=z[0];x<z[0]+z[2];x+=3){
                    int v=a.rgb(x,y);
                    if(!magenta(v))continue;
                    // Need at least 8 same-colour pixels in the horizontal marker band.
                    if(x+4<a.width()&&a.rgb(x+4,y)==v){
                        Found f=marker(a,x,y);
                        if(f!=null){px=f.x;py=f.y;misses=0;return f;}
                        // Skip a flat unrelated band quickly, but keep the next different color.
                        while(x+3<z[0]+z[2]&&a.rgb(x+3,y)==v)x+=3;
                    }
                }
            }
            return null;
        }
    }
    static class Parts {final byte[][] pieces;int count;Parts(int n){pieces=new byte[n][];}}
    public static final class Decoder {
        final LinkedHashMap<String,Parts> partial=new LinkedHashMap<>(16,.75f,true);
        final LinkedHashMap<String,Boolean> done=new LinkedHashMap<>(16,.75f,true);
        public int partialCount(){return partial.size();}
        public void forget(Packet packet){done.remove(packet.key());}
        public String feed(Packet packet){
            String key=packet.key();if(done.containsKey(key))return null;
            Parts v=partial.get(key);if(v==null||v.pieces.length!=packet.total){v=new Parts(packet.total);partial.put(key,v);}
            if(v.pieces[packet.part]==null){v.pieces[packet.part]=packet.data;v.count++;}
            while(partial.size()>1024)partial.remove(partial.keySet().iterator().next());
            if(v.count!=packet.total)return null;
            ByteArrayOutputStream out=new ByteArrayOutputStream();
            for(byte[] b:v.pieces)out.write(b,0,b.length);
            partial.remove(key);done.put(key,true);while(done.size()>4096)done.remove(done.keySet().iterator().next());
            return new String(out.toByteArray(),StandardCharsets.UTF_8);
        }
    }
}

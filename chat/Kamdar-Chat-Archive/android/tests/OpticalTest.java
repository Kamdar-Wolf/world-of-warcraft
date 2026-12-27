package cz.kamdar.chatarchive;
import java.nio.file.*;
import java.util.*;
public class OpticalTest {
    static Optical.Pixels paint(String payload,double dx,int ox,int oy,int low,int high){
        int w=510,h=230;int[] a=new int[w*h];Arrays.fill(a,0x172b33);
        int[] mark={5,3,6,2,4,1},mark2={2,4,1,5,3,6};
        for(int y=0;y<19;y++)for(int x=0;x<50;x++){
            int c;if(x==0)c=(y%2==0?0:7);else if(x==49)c=(y%2==0?7:0);else if(y==0)c=mark[(x-1)/8];else if(y==1)c=mark2[(x-1)/8];else if(y==18)c=0;else c=payload.charAt((y-2)*48+x-1)-'0';
            int rgb=((c&4)!=0?high:low)<<16|((c&2)!=0?high:low)<<8|((c&1)!=0?high:low);
            for(int yy=(int)Math.round(oy+y*dx);yy<(int)Math.round(oy+(y+1)*dx);yy++)for(int xx=(int)Math.round(ox+x*dx);xx<(int)Math.round(ox+(x+1)*dx);xx++)a[yy*w+xx]=rgb;
        }
        return new Optical.Pixels(){public int width(){return w;}public int height(){return h;}public int rgb(int x,int y){return a[y*w+x];}};
    }
    public static void main(String[] args)throws Exception{
        List<String> frames=Files.readAllLines(Paths.get(args[0]));int count=0;
        for(double d:new double[]{1.5,1.65,1.75,1.9,2,2.1,2.3,2.5,3.3,4,5.5})for(int[] col:new int[][]{{14,66},{14,97},{0,255}})for(int[] xy:new int[][]{{12,15},{2,3},{18,20}}){
            Optical.Locator l=new Optical.Locator();Optical.Decoder decoder=new Optical.Decoder();boolean row=false,heartbeat=false;
            for(String frame:frames){Optical.Found f=l.find(paint(frame,d,xy[0],xy[1],col[0],col[1]));if(f==null)throw new AssertionError("marker "+d+" "+Arrays.toString(col));String r=decoder.feed(f.packet);if(r!=null){if(r.contains("heartbeat"))heartbeat=true;if(r.contains("Čau")&&r.contains("item:19019"))row=true;}}
            if(!row||!heartbeat)throw new AssertionError("Lua decode");count++;
        }
        System.out.println("Actual Lua frames decoded on Android Java core in "+count+" synthetic profiles. Unicode, item, heartbeat OK.");
    }
}

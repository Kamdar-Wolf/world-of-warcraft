package cz.kamdar.chatarchive;
import android.app.*;
import android.content.*;
import android.content.pm.ServiceInfo;
import android.content.res.Configuration;
import android.graphics.PixelFormat;
import android.hardware.display.*;
import android.media.*;
import android.media.projection.*;
import android.os.*;
import android.util.DisplayMetrics;
import android.view.WindowManager;
import android.graphics.Rect;
import java.nio.ByteBuffer;
import org.json.*;
public final class CaptureService extends Service {
    static final String STOP="cz.kamdar.chatarchive.STOP";
    static final int NOTICE=140;
    HandlerThread thread;Handler handler;MediaProjection projection;VirtualDisplay display;ImageReader reader;
    final Optical.Locator locator=new Optical.Locator();final Optical.Decoder decoder=new Optical.Decoder();
    long lastFrame,lastFound,lastPacketAt;String lastPacket="";int w,h,density;boolean closing;
    final MediaProjection.Callback callback=new MediaProjection.Callback(){
        @Override public void onStop(){State.status="Android ukončil sdílení obrazovky. Spusť nový přenos.";stopSelf();}
        @Override public void onCapturedContentResize(int width,int height){if(width>0&&height>0&&display!=null)resize(width,height);}
    };
    @Override public IBinder onBind(Intent intent){return null;}
    @Override public void onCreate(){
        super.onCreate();LocalWeb.get(this).start();thread=new HandlerThread("KCA-optical");thread.start();handler=new Handler(thread.getLooper());
        NotificationManager nm=getSystemService(NotificationManager.class);nm.createNotificationChannel(new NotificationChannel("kca_capture","Záznam herního chatu",NotificationManager.IMPORTANCE_LOW));
    }
    Notification notice(){
        PendingIntent open=PendingIntent.getActivity(this,0,new Intent(this,MainActivity.class),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent stop=PendingIntent.getService(this,1,new Intent(this,CaptureService.class).setAction(STOP),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
        return new Notification.Builder(this,"kca_capture").setSmallIcon(R.drawable.ic_kca).setContentTitle("Kamdar Chat Archive").setContentText("Lokální čtení KCA pruhu • zastavíš zde").setOngoing(true).setContentIntent(open).addAction(new Notification.Action.Builder(null,"Zastavit",stop).build()).build();
    }
    @Override public int onStartCommand(Intent intent,int flags,int id){
        if(intent==null||STOP.equals(intent.getAction())){stopSelf();return START_NOT_STICKY;}
        if(projection!=null)return START_NOT_STICKY;
        try{
            if(Build.VERSION.SDK_INT>=29)startForeground(NOTICE,notice(),ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION);else startForeground(NOTICE,notice());
            Intent data=Build.VERSION.SDK_INT>=33?intent.getParcelableExtra("data",Intent.class):(Intent)intent.getParcelableExtra("data");
            if(data==null)throw new IllegalArgumentException("Chybí souhlas se sdílením.");
            MediaProjectionManager manager=getSystemService(MediaProjectionManager.class);projection=manager.getMediaProjection(intent.getIntExtra("result",Activity.RESULT_CANCELED),data);
            if(projection==null)throw new IllegalStateException("Sdílení nebylo povoleno.");
            projection.registerCallback(callback,handler);
            DisplayMetrics dm=getResources().getDisplayMetrics();density=dm.densityDpi;
            if(Build.VERSION.SDK_INT>=30){Rect b=getSystemService(WindowManager.class).getMaximumWindowMetrics().getBounds();w=b.width();h=b.height();}else{getSystemService(WindowManager.class).getDefaultDisplay().getRealMetrics(dm);w=dm.widthPixels;h=dm.heightPixels;}
            reader=makeReader(w,h);
            display=projection.createVirtualDisplay("KCA capture",w,h,density,DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,reader.getSurface(),null,handler);
            State.capturing=true;State.bridge=false;State.status="Hledám KCA pruh. Přepni se do hry a zapni /kca bridge bright.";
            DriveSync.get(this).start();
        }catch(Exception e){State.status="Přenos nelze spustit: "+e.getMessage();stopSelf();}
        return START_NOT_STICKY;
    }
    ImageReader makeReader(int width,int height){
        ImageReader r=ImageReader.newInstance(width,height,PixelFormat.RGBA_8888,3);
        r.setOnImageAvailableListener(this::frame,handler);return r;
    }
    void resize(int width,int height){
        if(closing||display==null||(width==w&&height==h))return;
        try{
            ImageReader old=reader;reader=makeReader(width,height);
            display.resize(width,height,density);display.setSurface(reader.getSurface());if(old!=null)old.close();w=width;h=height;
        }catch(Exception e){State.status="Změna velikosti selhala: "+e.getMessage();stopSelf();}
    }
    @Override public void onConfigurationChanged(Configuration c){
        super.onConfigurationChanged(c);
        if(Build.VERSION.SDK_INT<34&&projection!=null)handler.post(()->{DisplayMetrics dm=new DisplayMetrics();getSystemService(WindowManager.class).getDefaultDisplay().getRealMetrics(dm);resize(dm.widthPixels,dm.heightPixels);});
    }
    void frame(ImageReader r){
        if(closing)return;
        try(Image image=r.acquireLatestImage()){
            if(image==null)return;long now=SystemClock.elapsedRealtime();
            if(now-lastFrame<55)return;lastFrame=now;
            Image.Plane plane=image.getPlanes()[0];ByteBuffer b=plane.getBuffer();int offset=b.position(),rs=plane.getRowStride(),ps=plane.getPixelStride(),iw=image.getWidth(),ih=image.getHeight();
            Optical.Pixels pixels=new Optical.Pixels(){public int width(){return iw;}public int height(){return ih;}
                public int rgb(int x,int y){int i=offset+y*rs+x*ps;if(i<0||i+2>=b.limit())return 0;return ((b.get(i)&255)<<16)|((b.get(i+1)&255)<<8)|(b.get(i+2)&255);}};
            Optical.Found found=locator.find(pixels);
            if(found==null){if(now-lastFound>2500){State.bridge=false;State.status="Pruh nevidím. Odkryj hru nebo použij /kca bridge bright.";}return;}
            lastFound=now;State.bridge=true;State.status="Pruh připojen – kontrolní součet OK.";
            Optical.Packet p=found.packet;String key=p.key()+":"+p.part;
            if(key.equals(lastPacket)&&now-lastPacketAt<2000)return;
            lastPacket=key;lastPacketAt=now;State.packets++;
            String raw=decoder.feed(p);State.partial=decoder.partialCount();if(raw==null)return;
            try{
                JSONObject row=new JSONObject(raw);if("heartbeat".equals(row.optString("kca"))){State.pending=row.optInt("pending",-1);State.retry=row.optInt("retry",-1);State.gameCount=row.optInt("count",-1);State.heartbeat=ArchiveStore.now();}
                else{if(ArchiveStore.get(this).add(row)){State.messages++;State.lastMessage=ArchiveStore.now();}}
            }catch(Exception e){decoder.forget(p);State.status="Zápis záznamu selhal; čekám na opakování.";}
        }catch(IllegalStateException e){if(!closing)State.status="Čekám na nový obrázek.";}
        catch(Exception e){if(!closing)State.status="Chyba dekodéru: "+e.getClass().getSimpleName();}
    }
    @Override public void onDestroy(){
        closing=true;State.capturing=false;State.bridge=false;
        if(State.status.startsWith("Pruh")||State.status.startsWith("Hledám"))State.status="Přenos zastaven.";
        MediaProjection p=projection;projection=null;
        if(p!=null){try{p.unregisterCallback(callback);}catch(Exception ignored){}}
        if(display!=null){display.release();display=null;}if(reader!=null){reader.close();reader=null;}
        if(p!=null)p.stop();if(thread!=null)thread.quitSafely();stopForeground(STOP_FOREGROUND_REMOVE);
        DriveSync.get(this).kick();super.onDestroy();
    }
}

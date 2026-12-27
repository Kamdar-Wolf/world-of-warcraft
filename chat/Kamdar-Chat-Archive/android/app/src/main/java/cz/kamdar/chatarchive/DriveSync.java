package cz.kamdar.chatarchive;
import android.content.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.*;
import java.net.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.*;

final class DriveSync {
    static final int CHUNK=1000;
    static DriveSync instance;
    final Context ctx;final SharedPreferences prefs;final ScheduledExecutorService worker=Executors.newSingleThreadScheduledExecutor();
    final AtomicBoolean started=new AtomicBoolean(),queued=new AtomicBoolean();
    volatile boolean activityVisible;
    static synchronized DriveSync get(Context c){if(instance==null)instance=new DriveSync(c.getApplicationContext());return instance;}
    DriveSync(Context c){
        ctx=c;prefs=c.getSharedPreferences("kca-drive",Context.MODE_PRIVATE);
        if(!prefs.contains("device"))prefs.edit().putString("device",UUID.randomUUID().toString().replace("-","")).commit();
    }
    String device(){return prefs.getString("device","");}
    boolean enabled(){return prefs.getBoolean("enabled",false);}
    String url(){return prefs.getString("url","");}
    String key(){return prefs.getString("key","");}
    String folder(){return prefs.getString("folder","");}
    long synced(){return prefs.getLong("synced",0);}
    static boolean validUrl(String u){return u.matches("https://script\\.google\\.com/macros/s/[A-Za-z0-9_-]+/exec");}
    void configure(String u,String k,boolean on){
        if(!validUrl(u)||!k.matches("[A-Fa-f0-9]{64}"))throw new IllegalArgumentException("Vlož platné /exec URL a 64znakový klíč ze setup.");
        SharedPreferences.Editor ed=prefs.edit().putString("url",u).putString("key",k).putBoolean("enabled",on).putString("revision",UUID.randomUUID().toString());
        if(!u.equals(url())||!k.equals(key()))ed.putLong("synced",0).remove("folder");
        ed.commit();State.cloud=on?"Disk nastaven – čeká na synchronizaci.":"Záloha pozastavena.";if(on)kick();
    }
    void pause(){prefs.edit().putBoolean("enabled",false).putString("revision",UUID.randomUUID().toString()).apply();State.cloud="Záloha na Disk pozastavena.";}
    void start(){if(started.compareAndSet(false,true))worker.scheduleWithFixedDelay(()->{if(State.capturing||activityVisible)runSafe();},10,60,TimeUnit.SECONDS);}
    void kick(){start();if(queued.compareAndSet(false,true))worker.execute(()->{try{runSafe();}finally{queued.set(false);}});}
    void runSafe(){
        if(!enabled())return;
        try{sync();}catch(Exception e){State.cloud="Disk: synchronizace neúspěšná ("+safeError(e)+"). Zprávy jsou lokálně; zkusím znovu.";}
    }
    static String safeError(Exception e){
        if(e instanceof IOException&&e.getMessage()!=null&&e.getMessage().matches("(HTTP [0-9]{3}|Odpověď mimo protokol|Server odmítl požadavek|Neplatné přesměrování|Příliš velký balík|Klíč odmítnut)"))return e.getMessage();
        return e.getClass().getSimpleName();
    }
    void sync()throws Exception{
        String u=url(),secret=key(),revision=prefs.getString("revision","");
        if(!validUrl(u)||!secret.matches("[A-Fa-f0-9]{64}"))throw new IOException("Odpověď mimo protokol");
        ArchiveStore store=ArchiveStore.get(ctx);long max=store.latest(),last=synced();
        if(max<=last){
            // With no new data the last successful upload remains visible.
            if(last==0&&!revision.equals(prefs.getString("checkedRevision",""))){
                JSONObject answer=post(u,new JSONObject().put("v",1).put("key",secret).put("device",device()).put("op","ping").toString().getBytes(StandardCharsets.UTF_8));
                if(!answer.optBoolean("ok"))throw new IOException("auth".equals(answer.optString("error"))?"Klíč odmítnut":"Server odmítl požadavek");
                if(!enabled()||!revision.equals(prefs.getString("revision","")))return;
                prefs.edit().putString("checkedRevision",revision).commit();
            }
            if(last==0)State.cloud="Disk ověřen – zatím žádné zprávy.";
            return;
        }
        State.cloud="Disk: odesílám čekající historii…";
        // Bound each pass to 4 chunks; backlog is picked up by subsequent cycles.
        for(int pass=0;pass<4&&last<max;pass++){
            if(!enabled()||!revision.equals(prefs.getString("revision","")))return;
            long index=last/CHUNK,start=index*CHUNK;JSONArray rows=store.rows(start,CHUNK);if(rows.length()==0)break;
            long end=rows.getJSONObject(rows.length()-1).getLong("seq");
            JSONObject body=new JSONObject().put("v",1).put("key",secret).put("device",device()).put("chunk",index+1).put("end",end)
                .put("txt",ArchiveStore.txt(rows)).put("html",store.html(rows)).put("jsonl",ArchiveStore.jsonl(rows));
            byte[] data=body.toString().getBytes(StandardCharsets.UTF_8);if(data.length>12_000_000)throw new IOException("Příliš velký balík");
            JSONObject answer=post(u,data);
            if(!answer.optBoolean("ok"))throw new IOException("auth".equals(answer.optString("error"))?"Klíč odmítnut":"Server odmítl požadavek");
            if(answer.optLong("end",-1)!=end)throw new IOException("Odpověď mimo protokol");
            if(!enabled()||!revision.equals(prefs.getString("revision","")))return;
            String folder=answer.optString("folder","");
            SharedPreferences.Editor ed=prefs.edit().putLong("synced",end).putString("lastSuccess",ArchiveStore.now());
            if(folder.matches("https://drive\\.google\\.com/drive/folders/[A-Za-z0-9_-]+"))ed.putString("folder",folder);
            ed.commit();last=end;State.cloud="Disk: uloženo "+last+" záznamů • "+ArchiveStore.now();
        }
        if(last<max)State.cloud+=" • čeká dalších "+(max-last);
    }
    static JSONObject post(String u,byte[] data)throws Exception{
        URL url=new URL(u);boolean send=true;
        for(int redirect=0;redirect<4;redirect++){
            HttpURLConnection c=(HttpURLConnection)url.openConnection();
            c.setInstanceFollowRedirects(false);c.setConnectTimeout(15000);c.setReadTimeout(45000);
            c.setRequestMethod(send?"POST":"GET");c.setRequestProperty("Accept","application/json");
            try{
                if(send){c.setDoOutput(true);c.setRequestProperty("Content-Type","application/json; charset=utf-8");c.setFixedLengthStreamingMode(data.length);try(OutputStream out=c.getOutputStream()){out.write(data);}}
                int code=c.getResponseCode();
                if(code==302||code==303){
                    String loc=c.getHeaderField("Location");if(loc==null)throw new IOException("Neplatné přesměrování");
                    URL dest=new URL(url,loc);
                    if(!"https".equals(dest.getProtocol())||!"script.googleusercontent.com".equals(dest.getHost()))throw new IOException("Neplatné přesměrování");
                    url=dest;send=false;continue;
                }
                if(code!=200)throw new IOException("HTTP "+code);
                String response;
                try(InputStream input=c.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream()){
                    byte[] buf=new byte[4096];int n;while((n=input.read(buf))!=-1){if(out.size()+n>100_000)throw new IOException("Odpověď mimo protokol");out.write(buf,0,n);}response=out.toString("UTF-8");
                }
                try{return new JSONObject(response);}catch(JSONException bad){throw new IOException("Odpověď mimo protokol");}
            }finally{c.disconnect();}
        }
        throw new IOException("Neplatné přesměrování");
    }
}

package cz.kamdar.chatarchive;
import android.content.Context;
import org.json.*;
import java.net.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

final class LocalWeb {
    static final int PORT=8765, MAX=12*1024*1024;
    static LocalWeb instance;
    static synchronized LocalWeb get(Context ctx){
        if(instance==null)instance=new LocalWeb(ctx.getApplicationContext());
        return instance;
    }
    final ArchiveStore store; final DriveSync cloud;
    final String token=UUID.randomUUID().toString()+UUID.randomUUID(), started=ArchiveStore.now();
    volatile ServerSocket server; volatile String error="";
    final ThreadPoolExecutor workers=new ThreadPoolExecutor(2,4,30,TimeUnit.SECONDS,new ArrayBlockingQueue<>(24),r->{Thread t=new Thread(r,"KCA-web-client");t.setDaemon(true);return t;});
    LocalWeb(Context ctx){store=ArchiveStore.get(ctx);cloud=DriveSync.get(ctx);}
    synchronized boolean start(){
        if(server!=null&&!server.isClosed())return true;
        try{
            ServerSocket s=new ServerSocket();s.setReuseAddress(true);s.bind(new InetSocketAddress(InetAddress.getByName("127.0.0.1"),PORT));server=s;error="";
            Thread t=new Thread(()->{while(!s.isClosed()){try{Socket c=s.accept();try{workers.execute(()->handle(c));}catch(RejectedExecutionException e){c.close();}}catch(IOException e){if(!s.isClosed())error=e.toString();break;}}},"KCA-local-web");t.setDaemon(true);t.start();return true;
        }catch(IOException e){error="Port 8765: "+e.getMessage();return false;}
    }
    JSONObject status()throws Exception{
        return new JSONObject().put("count",store.count()).put("maxSeq",store.latest()).put("archiveId",store.archiveId()).put("activity","Android · "+State.cloud).put("updated",State.lastMessage).put("version","1.5.0 Android").put("started",started)
        .put("token",token).put("bridge",State.status+" · "+State.cloud).put("bridgeConnected",State.bridge).put("transport",State.transport()).put("error",error).put("storage","Místní databáze Android").put("exportPending",false);
    }
    JSONObject poll(long after,String archive)throws Exception{
        JSONObject state=status();after=Math.max(0,after);
        boolean reset=(!archive.isEmpty()&&!archive.equals(state.getString("archiveId")))||after>state.getLong("maxSeq");
        JSONArray all=store.rows(reset?0:after,1001),items=new JSONArray();
        for(int i=0;i<Math.min(all.length(),1000);i++)items.put(all.getJSONObject(i));
        return new JSONObject().put("status",state).put("rows",items).put("more",all.length()>1000).put("reset",reset);
    }
    static String line(InputStream in,int max)throws IOException{
        ByteArrayOutputStream b=new ByteArrayOutputStream();int c;
        while((c=in.read())!=-1){if(c==10)return b.toString("UTF-8").replaceFirst("\\r$","");if(b.size()>=max)throw new IOException("Header too long");b.write(c);}
        if(b.size()==0)return null;throw new EOFException();
    }
    static Map<String,String> query(URI uri)throws Exception{
        Map<String,String> m=new HashMap<>();String q=uri.getRawQuery();if(q==null)return m;
        for(String a:q.split("&")){String[] p=a.split("=",2);m.put(URLDecoder.decode(p[0],"UTF-8"),p.length==2?URLDecoder.decode(p[1],"UTF-8"):"");}return m;
    }
    static void send(OutputStream out,int code,String type,String text)throws IOException{
        byte[] bytes=text.getBytes(StandardCharsets.UTF_8);
        String msg=code==200?"OK":code==403?"Forbidden":code==404?"Not Found":code==413?"Payload Too Large":"Bad Request";
        String h="HTTP/1.1 "+code+" "+msg+"\r\nContent-Type: "+type+"; charset=utf-8\r\nContent-Length: "+bytes.length+"\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nX-Frame-Options: DENY\r\nContent-Security-Policy: default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'self'; frame-src 'none'; base-uri 'none'; form-action 'none'\r\n\r\n";
        // Blob downloads and locally generated HTML are handled by the browser.
        out.write(h.getBytes(StandardCharsets.US_ASCII));out.write(bytes);out.flush();
    }
    static void json(OutputStream o,int code,JSONObject j)throws IOException{send(o,code,"application/json",j.toString());}
    static void fail(OutputStream o,int code,String msg)throws Exception{json(o,code,new JSONObject().put("error",msg));}
    void handle(Socket socket){
        try(Socket c=socket){
            c.setSoTimeout(6000);InputStream in=new BufferedInputStream(c.getInputStream());OutputStream out=new BufferedOutputStream(c.getOutputStream());
            try{
                String first=line(in,8192);if(first==null)return;String[] r=first.split(" ",3);
                if(r.length!=3||!r[1].startsWith("/")||r[1].startsWith("//")){fail(out,400,"Neplatný požadavek");return;}
                URI uri=new URI(r[1]);Map<String,String> headers=new HashMap<>();
                int total=0;String h;while((h=line(in,8192))!=null&&!h.isEmpty()){total+=h.length();if(total>32768)throw new IOException();int i=h.indexOf(':');if(i>0)headers.put(h.substring(0,i).toLowerCase(Locale.ROOT),h.substring(i+1).trim());}
                String host=headers.getOrDefault("host","");if(!(host.equals("127.0.0.1:8765")||host.equals("localhost:8765"))||"cross-site".equals(headers.get("sec-fetch-site"))){fail(out,403,"Pouze localhost");return;}
                String path=uri.getPath();
                if(r[0].equals("GET")){
                    if(path.equals("/")||path.equals("/chat")||path.equals("/Archiv.html")){send(out,200,"text/html",store.template().replace("__KCA_EMBEDDED_DATA__","[]"));return;}
                    if(path.equals("/health")){json(out,200,new JSONObject().put("ok",true).put("version","1.5.0 Android").put("port",PORT));return;}
                    if(path.equals("/api/status")){json(out,200,status());return;}
                    if(path.equals("/api/poll")){Map<String,String> q=query(uri);long a=0;try{a=Long.parseLong(q.getOrDefault("after","0"));}catch(Exception ignored){}json(out,200,poll(a,q.getOrDefault("archive","")));return;}
                    if(path.equals("/Archiv.txt")||path.equals("/Archiv.jsonl")){JSONArray a=store.rows(0,Integer.MAX_VALUE);send(out,200,"text/plain",path.endsWith(".txt")?ArchiveStore.txt(a):ArchiveStore.jsonl(a));return;}
                    fail(out,404,"Nenalezeno");return;
                }
                if(!r[0].equals("POST")||!(path.equals("/api/export")||path.equals("/api/importlog"))){fail(out,404,"Nenalezeno");return;}
                String origin=headers.get("origin");if((origin!=null&&!origin.equals("http://"+host))||!MessageDigest.isEqual(token.getBytes(StandardCharsets.UTF_8),headers.getOrDefault("x-kca-token","").getBytes(StandardCharsets.UTF_8))){fail(out,403,"Neplatný token");return;}
                int n=Integer.parseInt(headers.getOrDefault("content-length","0"));if(n<=0||n>MAX){fail(out,413,"Velikost importu");return;}
                byte[] b=new byte[n];new DataInputStream(in).readFully(b);JSONObject req=new JSONObject(new String(b,StandardCharsets.UTF_8));JSONObject result=store.importText(req.getString("text"));cloud.kick();json(out,200,result);
            }catch(Exception e){try{fail(out,400,"Požadavek nelze zpracovat");}catch(Exception ignored){}}
        }catch(IOException ignored){}
    }
}

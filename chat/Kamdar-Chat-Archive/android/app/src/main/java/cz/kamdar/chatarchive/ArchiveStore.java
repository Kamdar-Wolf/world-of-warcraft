package cz.kamdar.chatarchive;
import android.content.*;
import android.database.Cursor;
import android.database.sqlite.*;
import org.json.*;
import java.util.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.regex.*;
import java.security.MessageDigest;

final class ArchiveStore extends SQLiteOpenHelper {
    static final String[] KEYS={"id","time","category","channel","author","message","color","authorColor","character","realm","language","target","level"};
    static final String[] SHORT={"i","t","c","h","a","m","o","u","p","r","l","g","v"};
    static final Pattern MARKUP=Pattern.compile("\\|c[0-9a-fA-F]{8}|\\|r|\\|H([^|]+)\\|h(.*?)\\|h|\\|T.*?\\|t|\\|A.*?\\|a|\\|\\||\\|n",Pattern.DOTALL);
    static final Pattern ITEM=Pattern.compile("^item:(\\d+)(?::|$)");
    static final Pattern TXT=Pattern.compile("^\\[(.*?)\\]\\s*\\[([^\\]]+)\\]\\s*(.*)$");
    static final Pattern AUTHOR=Pattern.compile("^(?:\\[([^\\]]+)\\]|([^:]{1,120})):\\s*(.*)$");
    final Context ctx;
    static ArchiveStore instance;
    static synchronized ArchiveStore get(Context c){if(instance==null)instance=new ArchiveStore(c.getApplicationContext());return instance;}
    ArchiveStore(Context c){super(c,"archive.sqlite3",null,2);ctx=c;setWriteAheadLoggingEnabled(true);}
    @Override public void onCreate(SQLiteDatabase db){db.execSQL("CREATE TABLE chat(seq INTEGER PRIMARY KEY, id TEXT UNIQUE NOT NULL, data TEXT NOT NULL)");createMeta(db);}
    @Override public void onUpgrade(SQLiteDatabase d,int a,int b){createMeta(d);}
    void createMeta(SQLiteDatabase d){
        d.execSQL("CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)");
        d.execSQL("INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",new Object[]{"archive_id",UUID.randomUUID().toString()});
    }
    String archiveId(){try(Cursor c=getReadableDatabase().rawQuery("SELECT value FROM meta WHERE key='archive_id'",null)){c.moveToFirst();return c.getString(0);}}
    static String now(){return new SimpleDateFormat("yyyy-MM-dd HH:mm:ss",Locale.ROOT).format(new Date());}
    static String limit(String x,int n){return x.length()>n?x.substring(0,n):x;}
    static JSONObject normalize(JSONObject input)throws JSONException{
        JSONObject out=new JSONObject();boolean shortWire="row3".equals(input.optString("kca"));
        for(int i=0;i<KEYS.length;i++)out.put(KEYS[i],input.optString(shortWire?SHORT[i]:KEYS[i],""));
        String id=out.optString("id"),msg=out.optString("message");
        if(id.isEmpty()||id.length()>500||msg.isEmpty()||msg.length()>65536)return null;
        String cat=limit(out.optString("category").toUpperCase(Locale.ROOT),80);if(cat.isEmpty())cat="UNKNOWN";
        out.put("category",cat);String chan=out.optString("channel");if(chan.isEmpty())chan=cat;
        if(cat.equals("CHANNEL"))chan=chan.replaceFirst("^\\d+\\.\\s*","");
        out.put("channel",limit(chan,180));out.put("author",limit(plain(out.optString("author"),false),180));
        String time=out.optString("time");out.put("time",time.isEmpty()?now():limit(time,80));
        for(String k:new String[]{"color","authorColor"})if(!out.optString(k).matches("#[0-9a-fA-F]{6}"))out.put(k,"");
        if(!out.optString("level").matches("[1-9][0-9]{0,2}"))out.put("level","");
        out.put("source",input.optString("source","Android – optický přenos"));
        return out;
    }
    boolean add(JSONObject raw)throws JSONException{
        JSONObject row=normalize(raw);if(row==null)return false;
        ContentValues v=new ContentValues();v.put("id",row.getString("id"));v.put("data",row.toString());
        long seq=getWritableDatabase().insertWithOnConflict("chat",null,v,SQLiteDatabase.CONFLICT_IGNORE);
        return seq!=-1;
    }
    long latest(){try(Cursor c=getReadableDatabase().rawQuery("SELECT COALESCE(MAX(seq),0) FROM chat",null)){c.moveToFirst();return c.getLong(0);}}
    long count(){try(Cursor c=getReadableDatabase().rawQuery("SELECT COUNT(*) FROM chat",null)){c.moveToFirst();return c.getLong(0);}}
    JSONArray rows(long after,int limit)throws JSONException{
        JSONArray a=new JSONArray();
        try(Cursor c=getReadableDatabase().rawQuery("SELECT seq,data FROM chat WHERE seq>? ORDER BY seq LIMIT ?",new String[]{Long.toString(after),Integer.toString(limit)})){
            while(c.moveToNext()){JSONObject row=new JSONObject(c.getString(1));row.put("seq",c.getLong(0));a.put(row);}
        }
        return a;
    }
    static String plain(String s,boolean link){
        Matcher m=MARKUP.matcher(s);StringBuilder b=new StringBuilder();int last=0;
        while(m.find()){b.append(s,last,m.start());last=m.end();String raw=m.group();
            if(m.group(1)!=null){b.append(m.group(2));Matcher item=ITEM.matcher(m.group(1));
                if(link&&item.find())b.append(" (https://www.wowhead.com/wotlk/item=").append(item.group(1)).append(")");}
            else if(raw.equals("||"))b.append('|');else if(raw.equals("|n"))b.append('\n');
        }
        return b.append(s,last,s.length()).toString();
    }
    static String txt(JSONArray rows)throws JSONException{
        StringBuilder b=new StringBuilder("\ufeff");
        for(int i=0;i<rows.length();i++){JSONObject r=rows.getJSONObject(i);b.append('[').append(r.optString("time")).append("] [").append(r.optString("channel")).append("] ");
            String author=r.optString("author");if(!author.isEmpty())b.append(author).append(": ");b.append(plain(r.optString("message"),true)).append('\n');}
        return b.toString();
    }
    static String jsonl(JSONArray rows)throws JSONException{
        StringBuilder b=new StringBuilder("KCA1\n");for(int i=0;i<rows.length();i++)b.append(rows.getJSONObject(i).toString()).append('\n');return b.toString();
    }
    static String read(InputStream is)throws IOException{
        try(InputStream s=is;ByteArrayOutputStream o=new ByteArrayOutputStream()){byte[] b=new byte[16384];int n;while((n=s.read(b))!=-1)o.write(b,0,n);return new String(o.toByteArray(),StandardCharsets.UTF_8);}
    }
    String template()throws IOException{return read(ctx.getAssets().open("viewer.html"));}
    String html(JSONArray rows)throws Exception{
        String data=rows.toString().replace("&","\\u0026").replace("<","\\u003c").replace(">","\\u003e");
        return template().replace("__KCA_EMBEDDED_DATA__",data);
    }
    JSONObject importText(String text)throws Exception{
        if(text.length()>32_000_000)throw new IOException("Import max. 32 MB textu");
        text=text.replaceFirst("^\\ufeff","");
        if(text.trim().toLowerCase(Locale.ROOT).startsWith("<")){
            Matcher html=Pattern.compile("<script\\b[^>]*\\bid=[\"']data[\"'][^>]*>(.*?)</script\\s*>",Pattern.CASE_INSENSITIVE|Pattern.DOTALL).matcher(text);
            if(!html.find())throw new IOException("HTML neobsahuje KCA archiv");
            text=jsonl(new JSONArray(html.group(1)));
        }
        int added=0,errors=0,i=0;boolean jsonMode=text.trim().startsWith("KCA1")||text.trim().startsWith("{");
        SQLiteDatabase db=getWritableDatabase();db.beginTransaction();
        try{for(String ln:text.replace("\ufeff","").split("\\r?\\n")){
            i++;if(ln.trim().isEmpty()||ln.trim().equals("KCA1"))continue;
            try{
                JSONObject r;
                if(jsonMode)r=new JSONObject(ln);
                else{
                    Matcher m=TXT.matcher(ln);String t=now(),ch="Ostatní / nerozpoznané",a="",msg=ln;
                    if(m.matches()){t=m.group(1);if(t.matches("\\d{2}:\\d{2}:\\d{2}"))t=now().substring(0,10)+" "+t;
                        ch=m.group(2);msg=m.group(3);Matcher am=AUTHOR.matcher(msg);if(am.matches()){a=am.group(1)!=null?am.group(1):am.group(2);msg=am.group(3);}}
                    String cat=ch.toUpperCase(Locale.ROOT);
                    switch(cat){case "G":case "GUILD":cat="GUILD";ch="Guild";break;case "P":case "PARTY":cat="PARTY";ch="Party";break;case "S":case "SAY":cat="SAY";ch="Say";break;case "SYS":case "SYSTEM":cat="SYSTEM";ch="System";break;case "PL":case "PARTY LEADER":cat="PARTY_LEADER";ch="Party leader";break;default:cat="UNKNOWN";}
                    byte[] hash=MessageDigest.getInstance("SHA-256").digest((i+":"+ln).getBytes(StandardCharsets.UTF_8));
                    StringBuilder id=new StringBuilder("import:");for(byte b:hash)id.append(String.format(Locale.ROOT,"%02x",b&255));
                    r=new JSONObject().put("id",id.toString()).put("time",t).put("channel",ch).put("category",cat).put("author",a).put("message",msg);
                }
                r.put("source","Ruční import Android");if(add(r))added++;
            }catch(Exception e){errors++;}
        }db.setTransactionSuccessful();}finally{db.endTransaction();}
        return new JSONObject().put("added",added).put("errors",errors).put("count",count());
    }
}

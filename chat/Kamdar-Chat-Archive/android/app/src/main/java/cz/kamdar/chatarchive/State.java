package cz.kamdar.chatarchive;
import org.json.*;
final class State {
    static volatile boolean capturing=false,bridge=false;
    static volatile String status="Přenos není zapnutý.",lastMessage="",heartbeat="",cloud="Google Disk není nastaven.";
    static volatile long packets=0,messages=0;
    static volatile int pending=-1,retry=-1,gameCount=-1,partial=0;
    static JSONObject transport()throws JSONException{return new JSONObject().put("packets",packets).put("messages",messages).put("partial",partial).put("pending",pending<0?JSONObject.NULL:pending).put("retry",retry<0?JSONObject.NULL:retry).put("gameCount",gameCount<0?JSONObject.NULL:gameCount).put("writeQueue",0).put("lastMessage",lastMessage).put("heartbeatAt",heartbeat);}
}

package cz.kamdar.chatarchive;
import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.Color;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import android.text.InputType;
import java.io.*;
import java.util.concurrent.*;
import org.json.*;

public final class MainActivity extends Activity {
    static final int CAPTURE=101,EXPORT=102,FILE=103,IMPORT=104;
    static final int FG=Color.rgb(229,233,242), BG=Color.rgb(13,16,23), ACCENT=Color.rgb(119,214,189);
    final Handler ui=new Handler(Looper.getMainLooper());
    final ExecutorService io=Executors.newSingleThreadExecutor();
    WebView web;DriveSync cloud;ArchiveStore store;LocalWeb local;volatile boolean chatOnly;
    ValueCallback<Uri[]> fileCallback;
    byte[] pendingExport;volatile boolean destroyed;
    String started=ArchiveStore.now();
    @Override public void onCreate(Bundle state){
        super.onCreate(state);store=ArchiveStore.get(this);cloud=DriveSync.get(this);cloud.start();local=LocalWeb.get(this);local.start();
        LinearLayout root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);root.setBackgroundColor(BG);
        if(Build.VERSION.SDK_INT>=30){
            getWindow().setDecorFitsSystemWindows(false);
            root.setOnApplyWindowInsetsListener((v,insets)->{android.graphics.Insets a=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout());v.setPadding(a.left,a.top,a.right,a.bottom);return insets;});
        }
        web=new WebView(this);web.setBackgroundColor(BG);
        WebSettings settings=web.getSettings();settings.setJavaScriptEnabled(true);settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);settings.setAllowContentAccess(false);settings.setSupportMultipleWindows(false);settings.setJavaScriptCanOpenWindowsAutomatically(false);settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        web.setWebViewClient(new WebViewClient(){
            @Override public WebResourceResponse shouldInterceptRequest(WebView view,WebResourceRequest req){
                Uri uri=req.getUrl();
                if("https".equals(uri.getScheme())&&"kca.local".equals(uri.getHost())&&("/".equals(uri.getPath())||"/index.html".equals(uri.getPath()))){
                    try{
                        byte[] bytes=store.template().replace("__KCA_EMBEDDED_DATA__","[]").getBytes(java.nio.charset.StandardCharsets.UTF_8);
                        java.util.Map<String,String> headers=new java.util.HashMap<>();
                        headers.put("Content-Security-Policy","default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'none'; frame-src 'none'; base-uri 'none'; form-action 'none'");
                        headers.put("Cache-Control","no-store");
                        return new WebResourceResponse("text/html","UTF-8",200,"OK",headers,new ByteArrayInputStream(bytes));
                    }catch(Exception e){return new WebResourceResponse("text/plain","UTF-8",new ByteArrayInputStream("Nelze načíst archiv".getBytes()));}
                }
                return new WebResourceResponse("text/plain","UTF-8",new ByteArrayInputStream(new byte[0]));
            }
            @Override public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r){Uri u=r.getUrl();if("https".equals(u.getScheme())&&"kca.local".equals(u.getHost()))return false;if(r.isForMainFrame())external(u.toString());return true;}
        });
        web.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onShowFileChooser(WebView w,ValueCallback<Uri[]> callback,FileChooserParams params){
                if(fileCallback!=null)fileCallback.onReceiveValue(null);fileCallback=callback;
                Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE);
                try{startActivityForResult(i,FILE);return true;}catch(Exception e){fileCallback=null;callback.onReceiveValue(null);return true;}
            }
        });
        web.addJavascriptInterface(new Bridge(),"KCAAndroid");
        root.addView(web,new LinearLayout.LayoutParams(-1,0,1));setContentView(root);web.loadUrl("https://kca.local/index.html");

    }
    int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    Button button(String text,Runnable run){Button b=new Button(this);b.setText(text);b.setTextSize(12);b.setAllCaps(false);b.setMinHeight(dp(38));b.setMinimumHeight(dp(38));b.setPadding(dp(8),0,dp(8),0);b.setOnClickListener(v->run.run());return b;}
    void toast(String msg){Toast.makeText(this,msg,Toast.LENGTH_SHORT).show();}
    void setChatImmersive(boolean on){
        chatOnly=on;
        if(Build.VERSION.SDK_INT>=30){
            WindowInsetsController c=getWindow().getInsetsController();
            if(c!=null){if(on){c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);c.hide(WindowInsets.Type.systemBars());}else c.show(WindowInsets.Type.systemBars());}
        }else getWindow().getDecorView().setSystemUiVisibility(on?(View.SYSTEM_UI_FLAG_FULLSCREEN|View.SYSTEM_UI_FLAG_HIDE_NAVIGATION|View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY):0);
    }
    @Override public void onBackPressed(){if(chatOnly&&web!=null)web.evaluateJavascript("window.kcaExitChatOnly && window.kcaExitChatOnly()",null);else super.onBackPressed();}
    void openBrowser(){if(!local.start()){toast("Port 8765 není dostupný.");return;}try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse("http://127.0.0.1:8765/")));}catch(Exception e){toast("Prohlížeč nelze otevřít.");}}
    void beginCapture(){
        if(State.capturing)return;
        if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},77);
        else askProjection();
    }
    @Override public void onRequestPermissionsResult(int r,String[] p,int[] g){super.onRequestPermissionsResult(r,p,g);if(r==77)askProjection();}
    void askProjection(){
        try{MediaProjectionManager m=getSystemService(MediaProjectionManager.class);startActivityForResult(m.createScreenCaptureIntent(),CAPTURE);}
        catch(Exception e){toast("Sdílení obrazovky nelze spustit.");}
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==CAPTURE){
            if(result==RESULT_OK&&data!=null){Intent i=new Intent(this,CaptureService.class).putExtra("result",result).putExtra("data",data);startForegroundService(i);toast("Přepni se do hry a zapni /kca bridge bright.");}
            else toast("Povolení sdílení nebylo uděleno.");
        }else if(request==EXPORT){
            byte[] bytes=pendingExport;pendingExport=null;
            if(result==RESULT_OK&&data!=null&&data.getData()!=null&&bytes!=null){
                Uri dest=data.getData();io.execute(()->{try(OutputStream out=getContentResolver().openOutputStream(dest,"wt")){if(out==null)throw new IOException();out.write(bytes);runOnUiThread(()->toast("Soubor uložen."));}catch(Exception e){runOnUiThread(()->toast("Soubor nelze uložit."));}});
            }
        }else if(request==IMPORT&&result==RESULT_OK&&data!=null){
            java.util.ArrayList<Uri> uris=new java.util.ArrayList<>();
            if(data.getClipData()!=null)for(int k=0;k<data.getClipData().getItemCount();k++)uris.add(data.getClipData().getItemAt(k).getUri());
            else if(data.getData()!=null)uris.add(data.getData());
            io.execute(()->{int added=0,errors=0,failed=0;
                for(Uri uri:uris)try(InputStream in=getContentResolver().openInputStream(uri);ByteArrayOutputStream out=new ByteArrayOutputStream()){
                    if(in==null)throw new IOException();byte[] buffer=new byte[16384];int n;while((n=in.read(buffer))!=-1){if(out.size()+n>32_000_000)throw new IOException();out.write(buffer,0,n);}
                    JSONObject r=store.importText(out.toString("UTF-8"));added+=r.optInt("added");errors+=r.optInt("errors");
                }catch(Exception e){failed++;}
                cloud.kick();final String msg="Přidáno "+added+" zpráv · chyby "+errors+" · neúspěšné soubory "+failed;runOnUiThread(()->{toast(msg);if(web!=null)web.evaluateJavascript("refresh(true)",null);});
            });
        }else if(request==FILE){
            ValueCallback<Uri[]> cb=fileCallback;fileCallback=null;
            if(cb!=null)cb.onReceiveValue(result==RESULT_OK&&data!=null&&data.getData()!=null?new Uri[]{data.getData()}:null);
        }
    }
    void external(String url){
        try{Uri u=Uri.parse(url);if(!"https".equals(u.getScheme()))return;String host=u.getHost();
            if(host==null||!(host.equals("lasthavens.com")||host.equals("www.wowhead.com")||host.equals("drive.google.com")||host.equals("script.google.com")))return;
            startActivity(new Intent(Intent.ACTION_VIEW,u));
        }catch(Exception e){toast("Odkaz se nepodařilo otevřít.");}
    }
    void driveSettings(){
        LinearLayout content=new LinearLayout(this);content.setOrientation(LinearLayout.VERTICAL);content.setPadding(dp(20),dp(8),dp(20),dp(4));
        TextView hint=new TextView(this);hint.setText("Vlož /exec URL vlastního Google Apps Scriptu a tajný klíč ze setup. Zprávy se posílají pouze tam, přibližně jednou za minutu.");content.addView(hint);
        EditText url=new EditText(this);url.setHint("https://script.google.com/macros/s/…/exec");url.setSingleLine(true);url.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_URI);url.setText(cloud.url());content.addView(url);
        EditText key=new EditText(this);key.setHint("Tajný klíč (64 znaků)");key.setSingleLine(true);key.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD);key.setText(cloud.key());content.addView(key);
        Switch enabled=new Switch(this);enabled.setText("Automatická záloha");enabled.setChecked(cloud.enabled()||cloud.url().isEmpty());content.addView(enabled);
        TextView foot=new TextView(this);foot.setText("Návod a Code.gs jsou v instalačním balíčku. Souborům Google Disku se nemění sdílení.");foot.setTextSize(12);content.addView(foot);
        AlertDialog dlg=new AlertDialog.Builder(this).setTitle("Google Disk").setView(content).setNegativeButton("Zrušit",null).setNeutralButton("Pozastavit",(d,w)->cloud.pause()).setPositiveButton("Uložit",null).create();
        dlg.setOnShowListener(x->dlg.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            try{cloud.configure(url.getText().toString().trim(),key.getText().toString().trim(),enabled.isChecked());dlg.dismiss();toast("Nastavení uloženo.");}
            catch(Exception e){key.setError(e.getMessage());}
        }));dlg.show();
    }
    void createFile(String name,String mime,String text){
        runOnUiThread(()->{try{pendingExport=text.getBytes(java.nio.charset.StandardCharsets.UTF_8);Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(mime).putExtra(Intent.EXTRA_TITLE,name);startActivityForResult(i,EXPORT);}catch(Exception e){pendingExport=null;toast("Výběr souboru se nepodařil.");}});
    }
    void importDialog(){
        try{startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true),IMPORT);}
        catch(Exception e){toast("Výběr souboru se nepodařil.");}
    }
    void exportDialog(){
        new AlertDialog.Builder(this).setTitle("Uložit celý lokální archiv").setItems(new String[]{"HTML","TXT","JSONL"},(d,i)->{
            toast("Připravuji export…");io.execute(()->{try{JSONArray a=store.rows(0,Integer.MAX_VALUE);
                if(i==0)createFile("Archiv.html","text/html",store.html(a));else if(i==1)createFile("Archiv.txt","text/plain",ArchiveStore.txt(a));else createFile("Archiv.jsonl","text/plain",ArchiveStore.jsonl(a));}
                catch(Exception e){runOnUiThread(()->toast("Export selhal."));}});
        }).show();
    }
    public final class Bridge {
        @JavascriptInterface public String poll(String after,String archive){try{return local.poll(Long.parseLong(after),archive).toString();}catch(Exception e){return "{\"error\":\"Databázi nelze načíst\"}";}}
        @JavascriptInterface public String status(){try{return local.status().toString();}catch(Exception e){return "{\"error\":\"Stav nedostupný\"}";}}
        @JavascriptInterface public void setChatOnly(boolean on){runOnUiThread(()->setChatImmersive(on));}
        @JavascriptInterface public void openChatWindow(String query){runOnUiThread(()->{
            if(query==null||query.length()>16000||!query.startsWith("?panel=1")||!local.start()){toast("Okno chatu nelze otevřít.");return;}
            try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse("http://127.0.0.1:8765/chat"+query)));}catch(Exception e){toast("Prohlížeč nelze otevřít.");}
        });}
        @JavascriptInterface public void nativeAction(String action){runOnUiThread(()->{
            switch(action){
                case "start":beginCapture();break;
                case "stop":stopService(new Intent(MainActivity.this,CaptureService.class));break;
                case "drive":driveSettings();break;
                case "sync":if(cloud.enabled()){cloud.kick();toast("Synchronizaci jsem naplánoval.");}else driveSettings();break;
                case "folder":String f=cloud.folder();external(f.isEmpty()?"https://drive.google.com/drive/my-drive":f);break;
                case "import":importDialog();break;
                case "export":exportDialog();break;
                case "browser":openBrowser();break;
            }
        });}
        @JavascriptInterface public String importText(String text){try{JSONObject r=store.importText(text);cloud.kick();return r.toString();}catch(Exception e){return "{\"error\":\"Import selhal\"}";}}
        @JavascriptInterface public void exportText(String s){if(s!=null&&s.length()<25_000_000)createFile("Kamdar-filtrovane.txt","text/plain",s);}
        @JavascriptInterface public void exportAllTxt(){io.execute(()->{try{createFile("Archiv.txt","text/plain",ArchiveStore.txt(store.rows(0,Integer.MAX_VALUE)));}catch(Exception e){runOnUiThread(()->toast("Export selhal."));}});}
        @JavascriptInterface public void openLink(String url){runOnUiThread(()->external(url));}
    }
    @Override protected void onResume(){super.onResume();if(cloud!=null){cloud.activityVisible=true;cloud.kick();}}
    @Override protected void onPause(){super.onPause();if(cloud!=null)cloud.activityVisible=false;}
    @Override protected void onDestroy(){destroyed=true;if(web!=null){web.removeJavascriptInterface("KCAAndroid");web.destroy();}io.shutdown();super.onDestroy();}
}

package dev.lilac.animelet;

import android.content.*;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.os.Build;
import android.speech.tts.TextToSpeech;
import java.util.concurrent.*;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    // A single writer prevents an older save from overwriting a newer one.
    static final ExecutorService worker = Executors.newSingleThreadExecutor();
    private MethodChannel.Result pending;
    private TextToSpeech voice;
    private boolean ready;
    static String read(Context context, String value) {
        try(SQLiteDatabase db=context.openOrCreateDatabase("room.db",0,null)) {
            db.execSQL("CREATE TABLE IF NOT EXISTS state(id INTEGER PRIMARY KEY, body TEXT)");
            if(value!=null) db.execSQL("INSERT OR REPLACE INTO state VALUES(1,?)",new Object[]{value});
            try(Cursor c=db.rawQuery("SELECT body FROM state WHERE id=1",null)){
                return c.moveToFirst()?c.getString(0):null;
            }
        }
    }
    @Override public void configureFlutterEngine(FlutterEngine engine){
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(),"animelet/local")
          .setMethodCallHandler((call,result)->{
            switch(call.method){
                case "load": case "save":
                    worker.execute(()->{
                        try {
                            String state=read(getApplicationContext(),(String)call.arguments);
                            if(call.arguments!=null) Reminder.sync(getApplicationContext(),state);
                            runOnUiThread(()->result.success(call.arguments==null?state:null));
                        } catch(Exception e){runOnUiThread(()->result.error("storage",e.toString(),null));}
                    });break;
                case "alerts":
                    if(Boolean.TRUE.equals(call.arguments) && Build.VERSION.SDK_INT>=33 &&
                      checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0){
                        if(pending!=null){result.success(false);return;}
                        pending=result;
                        requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},31);
                    } else result.success(call.arguments);
                    break;
                case "speak":
                    String text=(String)call.arguments;
                    if(voice==null){
                        voice=new TextToSpeech(this,status->runOnUiThread(()->{
                            ready=status==TextToSpeech.SUCCESS;
                            result.success(say(text));
                        }));
                    } else result.success(say(text));
                    break;
                default: result.notImplemented();
            }
          });
    }
    private boolean say(String text){
        if(!ready || voice==null || voice.getVoices()==null)return false;
        for(android.speech.tts.Voice v:voice.getVoices()){
            if(!v.isNetworkConnectionRequired() && "en".equals(v.getLocale().getLanguage()) &&
              voice.setVoice(v)==TextToSpeech.SUCCESS)
                return voice.speak(text,TextToSpeech.QUEUE_FLUSH,null,"line")==TextToSpeech.SUCCESS;
        }
        return false;
    }
    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code==31 && pending!=null){pending.success(results.length>0 && results[0]==0);pending=null;}
    }
    @Override protected void onDestroy(){
        if(voice!=null)voice.shutdown();
        super.onDestroy();
    }
}

package dev.lilac.animelet;

import android.content.*;
import java.io.*;
import android.graphics.*;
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
    private volatile String active;
    private MethodChannel.Result imageResult;
    private void schedule(String state){
        try {Reminder.sync(getApplicationContext(),state);}
        catch(Exception e){ android.util.Log.w("Animelet","Reminder unavailable",e); }
    }
    // Android grants access only to the selected picture. Store a bounded
    // copy in app-private storage so the journal survives gallery changes.
    @Override protected void onActivityResult(int code,int status,Intent data){
        super.onActivityResult(code,status,data);
        if(code!=52||imageResult==null)return;
        MethodChannel.Result result=imageResult;
        imageResult=null;
        if(status!=RESULT_OK||data==null||data.getData()==null){result.success(null);return;}
        worker.execute(()->{
            try {
                BitmapFactory.Options opts=new BitmapFactory.Options();
                opts.inJustDecodeBounds=true;
                try(InputStream in=getContentResolver().openInputStream(data.getData())){
                    BitmapFactory.decodeStream(in,null,opts);
                }
                opts.inJustDecodeBounds=false;
                opts.inSampleSize=1;
                while(Math.max(opts.outWidth,opts.outHeight)/opts.inSampleSize>1600)opts.inSampleSize*=2;
                Bitmap picture;
                try(InputStream in=getContentResolver().openInputStream(data.getData())){
                    picture=BitmapFactory.decodeStream(in,null,opts);
                }
                if(picture==null)throw new IOException();
                File image=File.createTempFile("journal_",".jpg",getFilesDir());
                try(OutputStream out=new FileOutputStream(image)){
                    if(!picture.compress(Bitmap.CompressFormat.JPEG,89,out))throw new IOException();
                }finally{picture.recycle();}
                runOnUiThread(()->result.success(image.getAbsolutePath()));
            }catch(Exception e){runOnUiThread(()->result.error("photo","Cannot read image",null));}
        });
    }
    @Override public void configureFlutterEngine(FlutterEngine engine){
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(),"animelet/local")
          .setMethodCallHandler((call,result)->{
            switch(call.method){
                case "photo":
                    if(active==null||imageResult!=null){result.success(null);return;}
                    imageResult=result;
                    try{startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"),52);}
                    catch(ActivityNotFoundException e){imageResult=null;result.error("photo","No picker",null);}
                    break;
                case "copyLocal": case "account": case "save": case "logout": case "resume": case "guest": case "cloud":
                    worker.execute(()->{
                        try{
                            SharedPreferences prefs=getSharedPreferences("reminders",0);
                            String value=null;
                            if(call.method.equals("copyLocal")){
                                if(active==null||!active.startsWith("@cloud-"))throw new Profiles.AuthError("denied");
                                value=Profiles.login(this,call.argument("name"),call.argument("password"),false);
                            }else if(call.method.equals("guest") || call.method.equals("resume") || call.method.equals("cloud")){
                                String key=prefs.getString("owner",null);
                                if(call.method.equals("guest")){
                                    key=prefs.getString("deviceGuest",null);
                                    if(key==null){
                                        key="@guest-"+java.util.UUID.randomUUID();
                                        prefs.edit().putString("deviceGuest",key).apply();
                                    }
                                }else if(call.method.equals("cloud")){
                                    String id=call.argument("id");
                                    key="@cloud-"+java.util.UUID.fromString(id);
                                }else if(key!=null && key.startsWith("@cloud-")){
                                    // Cloud sessions can only be restored by Supabase.
                                    key=null;
                                }
                                if(key!=null){
                                    String body=Profiles.cache(this,key,!call.method.equals("resume"));
                                    if(body!=null){
                                        active=key;
                                        prefs.edit().putString("owner",key).apply();
                                        schedule(body);
                                        value=new org.json.JSONObject().put("key",key).put("body",body).toString();
                                    }
                                }
                            }else if(call.method.equals("account")){
                                String name=call.argument("name");
                                value=Profiles.login(this,name,call.argument("password"),Boolean.TRUE.equals(call.argument("register")));
                                active=name;
                                prefs.edit().putString("owner",name).apply();
                                schedule(value);
                            }else if(call.method.equals("logout")){
                                active=null;
                                prefs.edit().remove("owner").apply();
                                schedule("{}");
                            }else{
                                if(active==null||!active.equals(call.argument("name")))throw new Profiles.AuthError("denied");
                                String body=call.argument("body");
                                Profiles.save(this,active,body);
                                schedule(body);
                            }
                            final String response=value;
                            runOnUiThread(()->result.success(response));
                        }catch(Profiles.AuthError e){runOnUiThread(()->result.error(e.getMessage(),"Account unavailable",null));}
                        catch(Exception e){runOnUiThread(()->result.error("storage","Storage unavailable",null));}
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

package dev.lilac.animelet;

import android.app.*;
import android.content.*;
import android.os.Build;
import org.json.*;
import java.util.*;

// Keep one alarm for the next deadline. Rebuild it after reboot or edits.
// Inexact alarms avoid requiring special exact-alarm access.
public class Reminder extends BroadcastReceiver {
    static final String CHANNEL="study";
    static void sync(Context c,String raw) throws Exception {
        if(raw==null)return;
        JSONObject s=new JSONObject(raw);
        AlarmManager alarms=(AlarmManager)c.getSystemService(Context.ALARM_SERVICE);
        PendingIntent target=PendingIntent.getBroadcast(c,1,new Intent(c,Reminder.class),
            PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        long now=System.currentTimeMillis();
        long next=Long.MAX_VALUE;
        SharedPreferences delivered=c.getSharedPreferences("reminders",0);
        long last=delivered.getLong("through",0);
        if(s.optBoolean("alerts")){
            TreeMap<Long,List<String>> events=new TreeMap<>();
            JSONArray tasks=s.optJSONArray("tasks");
            if(tasks!=null)for(int i=0;i<tasks.length();i++){
                JSONObject task=tasks.getJSONObject(i);
                if(!task.optBoolean("done") && !task.isNull("due"))add(events,task.getLong("due"),task.getString("title"));
            }
            int who=s.optInt("who");
            JSONObject p=s.optJSONObject("p"+who);
            if(p!=null)add(events,p.getLong("last")+86400000L,
              new String[]{"Sakura","Ren","Mio","Yuzu"}[who]+" misses you!");
            if(!"ready".equals(s.optString("mode","ready")))
                add(events,s.getLong("end"),"focus".equals(s.optString("mode"))?
                   "Focus complete! Take a break.":"Break complete!");
            for(Map.Entry<Long,List<String>> event:events.entrySet()){
                long time=event.getKey();
                if(time>now){next=time;break;}
                if(time>last && now-time<86400000L)for(String message:event.getValue())
                    post(c,message);
            }
        }
        delivered.edit().putLong("through",now).apply();
        alarms.cancel(target);
        if(next<Long.MAX_VALUE)alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next,target);
    }
    static void add(TreeMap<Long,List<String>> map,long time,String text){
        if(!map.containsKey(time))map.put(time,new ArrayList<>());
        map.get(time).add(text);
    }
    static void post(Context c,String message){
        NotificationManager n=(NotificationManager)c.getSystemService(Context.NOTIFICATION_SERVICE);
        Notification.Builder b;
        if(Build.VERSION.SDK_INT>=26){
            n.createNotificationChannel(new NotificationChannel(CHANNEL,"Study & care",3));
            b=new Notification.Builder(c,CHANNEL);
        }else b=new Notification.Builder(c);
        PendingIntent open=PendingIntent.getActivity(c,0,new Intent(c,MainActivity.class),PendingIntent.FLAG_IMMUTABLE);
        n.notify(message.hashCode(),b.setContentTitle("Animelet").setContentText(message)
          .setContentIntent(open).setAutoCancel(true).setSmallIcon(android.R.drawable.ic_popup_reminder).build());
    }
    @Override public void onReceive(Context c,Intent intent){
        PendingResult token=goAsync();
        MainActivity.worker.execute(()->{
            try{sync(c,Profiles.reminderState(c));}
            catch(Exception e){android.util.Log.e("Animelet","Alarm refresh failed",e);}
            finally{token.finish();}
        });
    }
}

package dev.lilac.animelet;

import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

// All operations run on MainActivity.worker. A login selects one SQLite row.
// Only a salted password verifier is stored, never the password itself.
final class Profiles {
    static final class AuthError extends Exception {
        AuthError(String code) { super(code); }
    }
    private static byte[] derive(String password, byte[] salt, String algorithm) throws Exception {
        PBEKeySpec key = new PBEKeySpec(password.toCharArray(), salt, 600000, 256);
        try { return SecretKeyFactory.getInstance(algorithm).generateSecret(key).getEncoded(); }
        finally { key.clearPassword(); }
    }
    private static SQLiteDatabase open(Context c) {
        SQLiteDatabase db = c.openOrCreateDatabase("room.db",0,null);
        db.execSQL("CREATE TABLE IF NOT EXISTS profiles(name TEXT PRIMARY KEY, salt BLOB, verifier BLOB, algo TEXT, body TEXT)");
        db.execSQL("CREATE TABLE IF NOT EXISTS state(id INTEGER PRIMARY KEY, body TEXT)");
        return db;
    }
    static String login(Context c,String name,String password,boolean create) throws Exception {
        if(!name.matches("[a-z0-9_.-]{3,24}") || password.length()<8 || password.length()>128)
            throw new AuthError("denied");
        try(SQLiteDatabase db=open(c)){
            db.beginTransaction();
            try {
                String body;
                try(Cursor row=db.rawQuery("SELECT salt,verifier,algo,body FROM profiles WHERE name=?",new String[]{name})){
                    if(row.moveToFirst()){
                        if(create)throw new AuthError("taken");
                        byte[] actual=derive(password,row.getBlob(0),row.getString(2));
                        boolean good=MessageDigest.isEqual(row.getBlob(1),actual);
                        Arrays.fill(actual,(byte)0);
                        if(!good)throw new AuthError("denied");
                        body=row.getString(3);
                    }else{
                        if(!create)throw new AuthError("denied");
                        byte[] salt=new byte[16];
                        new SecureRandom().nextBytes(salt);
                        String algorithm=android.os.Build.VERSION.SDK_INT>=26?"PBKDF2WithHmacSHA256":"PBKDF2WithHmacSHA1";
                        body="{}";
                        // Transfer the old single-user save once, atomically.
                        try(Cursor old=db.rawQuery("SELECT body FROM state WHERE id=1 AND NOT EXISTS(SELECT 1 FROM profiles)",null)){
                            if(old.moveToFirst())body=old.getString(0);
                        }
                        db.execSQL("INSERT INTO profiles VALUES(?,?,?,?,?)",new Object[]{name,salt,derive(password,salt,algorithm),algorithm,body});
                        db.execSQL("DELETE FROM state WHERE id=1");
                    }
                }
                db.setTransactionSuccessful();
                return body;
            } finally { db.endTransaction(); }
        }
    }
    // Reserved keys cannot be chosen through local registration.
    static String cache(Context c,String name,boolean create){
        try(SQLiteDatabase db=open(c)){
            if(create) db.execSQL("INSERT OR IGNORE INTO profiles(name,body) VALUES(?,?)",new Object[]{name,"{}"});
            try(Cursor row=db.rawQuery("SELECT body FROM profiles WHERE name=?",new String[]{name})){
                return row.moveToFirst()?row.getString(0):null;
            }
        }
    }
    static void save(Context c,String name,String body){
        try(SQLiteDatabase db=open(c)){
            db.execSQL("UPDATE profiles SET body=? WHERE name=?",new Object[]{body,name});
        }
    }
    static String reminderState(Context c){
        String name=c.getSharedPreferences("reminders",0).getString("owner",null);
        if(name==null)return null;
        try(SQLiteDatabase db=open(c);Cursor row=db.rawQuery("SELECT body FROM profiles WHERE name=?",new String[]{name})){
            return row.moveToFirst()?row.getString(0):null;
        }
    }
}

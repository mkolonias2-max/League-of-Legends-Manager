package com.mkolonias.league;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import org.json.JSONObject;

// Test harness only. An Android Activity models four kinds of return from the player.
public final class ReplayProbe extends Activity {
    private static final String KEY = "league.fixture";

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String id = getIntent().getStringExtra(KEY);
        try {
            if (id == null || !id.matches("[0-9a-f]{32}")) throw new AssertionError("Invalid id");
            File packet = new File(getCacheDir(),"broadcast/" + id + ".json");
            JSONObject fixture = new JSONObject(new String(Files.readAllBytes(packet.toPath()), StandardCharsets.UTF_8));
            if (fixture.getInt("format") != 1 || fixture.getJSONArray("teams").length()!=2 ||
                    fixture.getJSONArray("frames").length()<26 || fixture.has("cash")) throw new AssertionError("Invalid fixture");
            int n = getPreferences(MODE_PRIVATE).getInt("step",0);
            if (!getPreferences(MODE_PRIVATE).edit().putInt("step",n+1).commit()) throw new AssertionError("Write failed");
            Intent reply = new Intent().putExtra(KEY,n==2?"outdated":id);
            if (n==0) setResult(RESULT_CANCELED,reply);
            else if (n==1) setResult(RESULT_FIRST_USER,reply);
            else setResult(RESULT_OK,reply);
            finish();
        } catch(Exception e) { throw new AssertionError(e); }
    }
}

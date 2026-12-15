package com.mkolonias.league;

import android.app.Activity;
import android.content.Intent;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Single-flight activity bridge. Large fixture data never travels over Binder. */
public final class LeagueBroadcast extends GodotPlugin {
    private static final String PLAYER = "com.unity3d.player.UnityPlayerActivity";
    private static final String KEY = "league.fixture";
    private static final int REQUEST = 0x4c4d;
    private String active;
    private String response;
    private File packet;

    public LeagueBroadcast(Godot engine) { super(engine); }
    @Override public String getPluginName() { return "LeagueBroadcast"; }

    @UsedByGodot
    public synchronized boolean launch(String ticket, String json) {
        Activity activity = getActivity();
        if (activity == null || active != null || ticket == null || !ticket.matches("[0-9a-f]{32}")) return false;
        if (json == null || json.isEmpty() || json.length() >= 1000000) return false;
        Intent intent = new Intent().setClassName(activity, PLAYER).putExtra(KEY, ticket);
        if (intent.resolveActivity(activity.getPackageManager()) == null) return false;
        File dir = new File(activity.getCacheDir(), "broadcast");
        if (!dir.isDirectory() && !dir.mkdirs()) return false;
        File[] old = dir.listFiles();
        if (old != null) for (File file : old) {
            if (file.getName().matches("[0-9a-f]{32}\\.json")) file.delete();
        }
        packet = new File(dir, ticket + ".json");
        try (FileOutputStream stream = new FileOutputStream(packet)) {
            stream.write(json.getBytes(StandardCharsets.UTF_8));
        } catch (IOException e) {
            clear();
            return false;
        }
        active = ticket;
        response = "waiting";
        activity.runOnUiThread(() -> {
            synchronized (LeagueBroadcast.this) {
                if (!ticket.equals(active)) return;
                try {
                    activity.startActivityForResult(intent, REQUEST);
                } catch (RuntimeException unableToStart) {
                    response = "fallback";
                }
            }
        });
        return true;
    }

    @Override public synchronized void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != REQUEST || active == null || !"waiting".equals(response)) return;
        String token = data == null ? null : data.getStringExtra(KEY);
        // A killed activity or a missing renderer can be replayed locally.
        if (token == null) response = "fallback";
        else if (!active.equals(token)) response = "cancelled";
        else if (resultCode == Activity.RESULT_OK) response = "done:" + active;
        else if (resultCode == Activity.RESULT_FIRST_USER) response = "fallback";
        else response = "cancelled";
    }

    @UsedByGodot
    public synchronized String status(String ticket) {
        if (active == null || !active.equals(ticket)) return "cancelled";
        String status = response;
        if (!"waiting".equals(status)) clear();
        return status;
    }

    private void clear() {
        if (packet != null) packet.delete();
        packet = null;
        response = active = null;
    }
}

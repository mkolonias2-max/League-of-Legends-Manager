"""Refuse to label a host-check APK or the regular viewer as a Unity build."""
from pathlib import Path
import subprocess
import sys
import zipfile

apk = Path(sys.argv[1])
sdk = Path(sys.argv[2]) / "build-tools" / "35.0.0"
subprocess.run([sdk/"apksigner", "verify", "--verbose", apk], check=True)
metadata = subprocess.check_output([sdk/"aapt", "dump", "badging", apk],text=True)
assert "package: name='com.mkolonias.leaguemanager.matches'" in metadata
assert "application-label:'League Manager'" in metadata
assert "launchable-activity: name='com.mkolonias.league.LeagueActivity'" in metadata
manifest = subprocess.check_output([sdk/"aapt", "dump", "xmltree", apk, "AndroidManifest.xml"],text=True)
for marker in ["com.unity3d.player.UnityPlayerActivity", ":match", "org.godotengine.plugin.v2.LeagueBroadcast"]:
    assert marker in manifest, marker
with zipfile.ZipFile(apk) as z:
    assert z.testzip() is None
    for lib in ["libgodot_android.so","libunity.so","libil2cpp.so"]:
        assert z.getinfo("lib/arm64-v8a/"+lib).file_size > 10000
    for file in ("assets/.godot/uid_cache.bin","assets/project.binary","assets/rosters.json",
                 "assets/broadcast/session.gdc","assets/broadcast/match_packet.gdc","assets/manager.gdc"):
        assert z.getinfo(file).file_size>0
    assert any(p.startswith("assets/bin/Data/") for p in z.namelist())
print("Verified Android signature, launch activity, match process and both ARM64 engines.")

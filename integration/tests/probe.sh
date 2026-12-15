#!/usr/bin/env bash
set -euo pipefail
workspace="$RUNNER_TEMP/host/launcher"
java="$workspace/src/main/java/com/mkolonias/league"
cp integration/tests/ReplayProbe.java "$java/"
sed -i 's/com.unity3d.player.UnityPlayerActivity/com.mkolonias.league.ReplayProbe/g' \
   "$java/LeagueBroadcast.java" "$RUNNER_TEMP/host/unityLibrary/src/main/AndroidManifest.xml"
# Use a test scene only on the emulator, without changing production scripts.
cp integration/tests/probe.gd "$workspace/leagueAssets/probe.gd"
cat > "$workspace/leagueAssets/Probe.tscn" <<'SCENE'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="Node"]
script = ExtResource("1")
SCENE
printf '[application]\nrun/main_scene="res://Probe.tscn"\n' > "$workspace/leagueAssets/override.cfg"

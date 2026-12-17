# League Manager — native Unity edition

This branch is the Unity-only successor to the hybrid League Manager. The earlier complete League Manager revision is preserved at 94202d8673d5310c265a43851638f03ab7890476. The separate snooker build branches are not used by this game.

## Native implementation
- Unity Canvas management screens, safe-area scaling, touch scrolling and a real-time club atrium.
- Original 60-club database and 116 Season 3 champion catalog.
- Five save slots, regional schedules, world playoffs, staff, academy, free agents, custom clubs, contracts, tactical plans, training, manual and automatic draft, and match history.
- Seeded C# simulation with a shared result packet for instant and watched matches, atomic pending-match checkpoints, and native scene handoff.
- Existing custom sculpted arena, rigged figures, dragon/Baron, VFX and audio; procedurally forged champion-style equipment. These are original interpretations rather than 116 individually authored Riot models.

The native edition has its own Android application ID and save schema. Legacy hybrid save import is not implemented; keep the prior installation. Native export/import is currently path-based. This is a new port, not a byte-for-byte reproduction of the old simulation or an assertion of complete gameplay parity.

## Matchday and recruitment overhaul (1.1)

- Read the fixture, lane matchups and form from Matchday. Watch in 3D with coaching calls at 8 and 19 minutes, or settle instantly. Calls affect future match events only and persist across resume.
- Choose weekly practice and one paid team activity. Activities trade cost for cohesion plus a distinct match-day effect; cohesion falls between weeks.
- Buy and sell contracted players between clubs. Free agents and transfer targets can decline; the market hides unwilling players by default, while optional wage premiums can persuade some targets.
- Youth arrive during the regional season. New intake alerts open the academy directly. Staff candidates have role-specific ratings and different perks, fees and recurring costs.

## Build
Unity 6000.0.62f1, project directory `integration/Unity`, Android ARM64, IL2CPP, landscape. Cloud pre-build hook `integration/cloud.sh` is a no-op; pre-export method `LeagueManager.AndroidBuild.Configure` creates the native scene and runs editor regression checks. Local batch build method `LeagueManager.AndroidBuild.Build` generates `integration/Unity/Build/League-Manager-Unity.apk`.

The APK postprocessor rejects any Godot library or exported management assets. There is no Java bridge or external management runtime.

The .NET smoke workflow exercises the native simulation, draft, saves and career progression against a minimal portable Unity API shim. Unity editor checks and physical-device graphics/playability testing are separate.

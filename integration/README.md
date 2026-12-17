# League Manager — native Unity edition

This branch is the Unity-only successor to the hybrid League Manager. The earlier complete League Manager revision is preserved at 94202d8673d5310c265a43851638f03ab7890476. The separate snooker build branches are not used by this game.

## Native implementation
- Unity Canvas management screens, safe-area scaling, touch scrolling and a real-time club atrium.
- Original 60-club database and 116 Season 3 champion catalog.
- Five save slots, regional schedules, world playoffs, staff, academy, free agents, custom clubs, contracts, tactical plans, training, manual and automatic draft, and match history.
- Seeded C# simulation with a shared result packet for instant and watched matches, atomic pending-match checkpoints, and native scene handoff.
- Existing custom sculpted arena, rigged figures, dragon/Baron, VFX and audio; procedurally forged champion-style equipment. These are original interpretations rather than 116 individually authored Riot models.

The native edition has its own Android application ID and save schema. Legacy hybrid save import is not implemented; keep the prior installation. Native export/import is currently path-based. This is a new port, not a byte-for-byte reproduction of the old simulation or an assertion of complete gameplay parity.

## 1.1.1
Custom clubs have one 72–76 OVR regional trialist for each role. Existing
custom saves get the same trialist pool without rewriting any signed players.
Standard wages, hiring fees, and star-player willingness still apply.

The broadcast adds a live tactical minimap, objective and teamfight stingers, and
visible gold momentum. Junglers can steal contested objectives with Smite, and
the steal decides ownership in the simulation. Previously saved replays keep
their original rules and results.

The original animated role meshes and objective creatures now have denser
rounded surfaces, crease-aware normals, and new sculpted armour / scale
details. The terrain minimap is painted from the actual arena geometry, not an
unregistered image. Rebuild the original packs with `python integration/art/forge.py`,
then the map with `python integration/art/render_map.py` (Pillow).

## 1.1.2
The expansion finance pass provides guaranteed league distributions, a weekly
cash forecast, and one-time catch-up funding for qualifying older saves. Loan
repayments require a surplus. Payroll and transfer fees still matter.

Academy rights offers name the buying club, its development plan and a fee.
Active players can be offered without benching; review any lineup vacancy
before confirming. Club purchases require credible seller cover. CPU clubs
trade with each other at regional windows and in the off-season, based on
position, player interest, depth and real AI transfer budgets. See Transfers →
League deals for completed moves.

## Build
Unity 6000.0.62f1, project directory `integration/Unity`, Android ARM64, IL2CPP, landscape. Cloud pre-build hook `integration/cloud.sh` is a no-op; pre-export method `LeagueManager.AndroidBuild.Configure` creates the native scene and runs editor regression checks. Local batch build method `LeagueManager.AndroidBuild.Build` generates `integration/Unity/Build/League-Manager-Unity.apk`.

The APK postprocessor rejects any Godot library or exported management assets. There is no Java bridge or external management runtime.

The .NET smoke workflow exercises the native simulation, draft, saves and career progression against a minimal portable Unity API shim. Unity editor checks and physical-device graphics/playability testing are separate.

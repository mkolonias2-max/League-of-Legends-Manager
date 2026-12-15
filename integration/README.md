# League Manager for Android

The standard build uses the existing viewer. The combined build launches a full-screen Unity player for watched matches after the draft. It uses a separate Android package so it can coexist with the standard app. Use Saves → Export on the existing installation and Import in an empty slot of the new one. Keep the original until the transferred career has been checked.

## Spectator controls in 0.8

Tap Director for the wide view. Drag across the field to orbit and pinch to zoom. Players opens both lineups. Tap a player to follow that fighter or tap Close-up to start with your mid laner. Unfollow restores the director. Hide HUD clears the display until you tap again.

Tap the time bar to jump within a minute. Short gold marks indicate objective fights. During a clash, open Ability log and tap an impact to replay it from the windup. Pause to switch the glow effect off or return to the classic viewer. The normal speed is 5.3 seconds per map minute with a brief slowdown at the deciding hit. Mute silences the ambient score and hit sounds.

The 19 original sculpts are packed in five compressed mesh resources. Run `python3 integration/art/forge.py` from the repository root to regenerate them. No downloaded character art or network access is required. The editor pre-export imports the bundled Barlow Condensed typeface and checks every impact and replay reset in the sample. This checks animation and state in the editor. Device testing is still needed for shader appearance, performance, audio balance and touch comfort.

## What runs where

Godot keeps the management screens, five save slots, drafts, simulation, instant results and career history. The Unity player reads the game's recorded fixture and stages its fights in 3D. It does not choose winners. The ten original role figures and two guardians depict the recorded events. Their positions and combat animation are illustrative.

The host passes a random 128-bit identifier to a private Android activity in the same APK, in the :match process. Only match data crosses the boundary in the app's cache directory. File names never come from the player. A result advances the schedule only when it matches the current slot, original fixture and open request. Returning twice, switching saves or resuming a different match cannot apply the result a second time. If Android reclaims the manager process, the pending game stays on disk for recovery.

Save & leave keeps the fixture for a replay from the beginning. Pause → Classic viewer replays the same outcome with the original viewer. The ability log shows landed casts and can jump to an individual windup. A missing player, invalid packet or failed launch falls back to the original viewer.

## Automated checks

The [Unity workflow](https://github.com/mkolonias2-max/League-of-Legends-Manager/actions/workflows/unity.yml) prepares a clean management export using Godot 4.5.1. It runs the session tests and checks one fixture per club against the career ledger. A separate .NET run reads the same data with the C# contract. The scripts also compile against a shared Unity reference API. This compile check does not start the Unity Editor.

The Android contract test installs a temporary probe activity in a separate Gradle test project. The Android emulator runs the real Godot Android runtime and host plug-in to test cancellation, fallback, stale completion and normal completion. Only the test project receives the probe. It is never published. These checks are independent of Unity activation.

## Unity Build Automation

Choose an Android build target on Windows 11 24H2 or macOS in Unity Cloud with access to the full Git repository. The Windows pre-build hook runs the pinned native Godot console exporter with PowerShell and verifies the archive checksum before extraction. The account owner controls build billing and signing. The initial target can be run manually with automatic builds disabled until the first export is confirmed.

| Setting | Value |
| --- | --- |
| Source branch | main |
| Project subfolder | integration/Unity |
| Editor | 6000.0.62f1 with Android and IL2CPP |
| Target | Android APK, ARM64 |
| Optional pre-build script, relative to repository | integration/cloud.sh |
| Pre-export method, no parameters | LeagueManager.AndroidBuild.Configure |
| Application ID | com.mkolonias.leaguemanager.matches |
| Signing for a first private test | Auto-generated debug keystore |

The pre-build script exports the management project. If the builder skips this hook, the Unity pre-export method runs the exporter from the checkout using the Unity project path and imports the icon. It then adds the viewer scene. Unity's post-generation hook integrates the Godot library and the match plugin into the Gradle launcher and makes the Unity player private. The two activities are packaged in one app. Use a persistent keystore for subsequent in-place updates.

## GitHub Actions

On main, the combined export job runs only with a configured GameCI activation. It needs UNITY_EMAIL and UNITY_PASSWORD plus either UNITY_LICENSE or UNITY_SERIAL, stored as GitHub Actions secrets. Never paste passwords or license data in chat, issues or commits. The Unity Cloud route does not need these repository secrets.

A successful licensed export must pass APK signature, launcher, private player, architecture, engine library and management asset checks before publication. Download the League-Manager-Unity-APK artifact. The regular League-Manager-APK artifact is the existing Godot-only game. If the Unity export job was skipped, no Unity build was produced.

## Local build

Run bash integration/prepare.sh from a full checkout. Use an activated Unity Editor with Android Build Support and call LeagueManager.AndroidBuild.Build in batch mode with buildTarget Android and projectPath integration/Unity. The output is integration/Unity/Build/League-Manager.apk. Run python3 integration/verify-apk.py with the APK and Android SDK root as arguments. Build hosts need Java 17 and Android SDK build tools 35.0.0 for the final package verification.

Before release, verify visual playback and frame pacing, one interrupted game, two consecutive matches and save recovery on an ARM64 Android device. The native integration test alone does not establish visual quality or physical device performance.

[Unity Android integration](https://docs.unity3d.com/6000.0/Documentation/Manual/UnityasaLibrary-Android.html) · [Godot Android library](https://docs.godotengine.org/en/4.5/tutorials/platform/android/android_library.html) · [GameCI activation](https://game.ci/docs/github/activation/) · [Unity Build Automation](https://docs.unity.com/en-us/build-automation/basic-build-configuration/overview)

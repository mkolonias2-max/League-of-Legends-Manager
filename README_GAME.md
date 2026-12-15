# League Manager

Android-first Godot 4.5 project, using the career-management design of Barry Hearn Simulator.

## Starting database
60 real organisations, 299 named professional players and one explicitly vacant ADC position in the historical Ultra Prime lineup. The database is a mixed 2026 scenario, not a claim about December 2026 or final 2027 rosters. Summer/split-three lineups are used where available; early 2026 entrants Oh My God, Ultra Prime, Los Ratones and Karmine Corp Blue are retained for extra playable clubs. Hena appears only for paiN Gaming because he transferred from Ultra Prime.

Roster references (public facts):
- https://www.sheepesports.com/us/all/transfers/lck?year=2026
- https://www.sheepesports.com/us/all/transfers/lpl?year=2026
- https://www.sheepesports.com/us/all/transfers/lec?year=2026
- https://www.sheepesports.com/us/all/transfers/lcs?year=2026
- https://www.sheepesports.com/us/all/transfers/lcp?year=2026
- https://www.sheepesports.com/us/all/transfers/cblol?year=2026
- https://www.esports.net/wiki/guides/lol-esports-2026-rosters/
- https://www.sheepesports.com/de/articles/all-lec-versus-2026-rosters/en

Player attributes, potential, ages, salaries, contract terms, fictional prospects and in-game market status are invented simulation parameters, not reported real-world facts. Real players not assigned a starter slot may be available in the alternate-history market; that does not assert that they are actual free agents or active professionals.

## Gameplay
Five role-specific positions, 14 attributes each, preferred champions, free agents, academy intake and one annual reroll, bench management, training, contract extensions, opponent tactics, finances, regional double round robins, international playoffs, season renewal and persistent match records. The competition format is custom, not an exact recreation of Riot's official formats.

The seeded event model generates farming, kills, assists, gold, damage, wards, objective control and victory. A 3D spectator arena replays the same events with original procedural models and terrain. This is a management simulation. The combat scenes illustrate the simulation with original characters and spell choreography.

Unofficial fan project. Not endorsed by Riot Games or the named teams. No original League of Legends client models, textures or audio are included. Names are used for identification in a simulation. Do not distribute or commercialize without checking applicable third-party rights.

## Saves
The opening screen offers five independent autosaves. Tap Saves in the header to change clubs, make a manual save, or use Save as to continue from a separate copy in an empty slot. Deleting a slot requires confirmation and removes its automatic backup. A saved match keeps its original outcome when resumed.

Use Export to save a portable JSON file before changing builds. Import on an empty slot restores a file, including its pending match and history. Keep a separate copy of the file outside the app.

League Manager installs alongside builds that used temporary Android signing keys. Export each career from the old installation, then choose Import on an empty slot. Keep the original app until you have checked your progress. Slot 1 retains the original internal filename for compatibility.

## Champion pool

All new drafts, including AI fixtures, draw from the 116 champions released through Season 3. Jinx is the final release. Yasuo arrived in the 2014 preseason. The 184 role choices are game-specific. Nunu uses his earlier name. The release cutoff applies to champion availability only. The club database and calendar retain their existing years.

On import, older preferences, active drafts and pending matches are checked against this pool. Unavailable picks and bans are reassigned without using the simulation RNG. Legal choices, completed game reports and match outcomes are preserved.

Release references

- https://wiki.leagueoflegends.com/en-us/Patch/Season_Three
- https://wiki.leagueoflegends.com/en-us/Patch/Season_2014
- https://www.loldoku.gg/champions/release-order

## Match day

Academy and free-agent placeholders get unique nicknames on creation and on load. The migration covers players already signed, the last training report, match reports and pending timelines. Open a player profile in Squad, Academy or Free agents and choose Edit nickname. Save the new nickname to change the player across this career.

The default 1× speed takes 3.45 seconds per match minute. Teamfights and objective contests pause the regular broadcast. Watch the engagement from the close camera, slow to half speed, pause, replay, skip the current scene or jump to the result. Last fight replays the previous encounter. Fight log pauses the action and lists all casts so far. Tap a row to replay that cast from the windup. The close-up records each takedown, depicts the securing side and plays original elemental abilities. Combat HP, damage numbers and spell names describe the staged exchange within that encounter. The match simulation owns the final statistics. Older timelines reconstruct takedown pairs from stat changes where the original result lacked the sequence.

## Presentation

The eight playstyles and signature picks are simulation choices. Composition influences pressure, jungle skirmishes, late-game scaling, objectives, teamfights and side lanes. Name reference: https://www.leagueoflegends.com/en-us/champions/

The moonlit fortress, five role illustrations, team crests and game icon are original artwork. The role portraits identify positions across all clubs. The match models are original role-based pieces. Animated avatars, the two guardians, environment and spell effects use procedural geometry in combat/. UI icons come from https://github.com/lucide-icons/lucide and fonts from https://github.com/google/fonts (Cinzel, Barlow and Barlow Condensed). Notices and licenses ship in ui/.

## Verification
Use a clean XDG_DATA_HOME when running the tests. The Android workflow checks startup, career and slot persistence, recovery, roster actions, automatic drafting, existing roster migration, nickname edits, detailed match replay and result parity. It also renders a gallery of screens on a separate test career. The gallery is a separate artifact.

Including [reel] in a push commit message also records a 15-second test montage of dragon, teamfight and Baron from the actual game at 24 frames per second. The QA fixture uses a fixed lineup for coverage of elemental effects.

## Club management

Tap the eclipse for league standings, any hanging guardian for that player's profile or the active plan to open the tactics wheel. The progress ring around the eclipse shows the team's win percentage. The tiger, stag, owl, falcon and fox identify TOP, JNG, MID, ADC and SUP across all club screens. All eight academy recruits fit together in landscape.

Choose any of the seven symbols around the compass to change the default strategy. The opponent selector can override that choice for one club.

New career → Create club lets you enter a team name, a unique tag and one of six regions. The new club joins all 60 existing teams with $4 million, five open positions, no reserves and no employees. Tap a vacancy to filter free agents or use Academy. A gold Sign button fills a vacant starting role. Additional players go to the bench. Only you can hire. A full roster is required before advancing, and staff remain optional.

Each player's weekly training target defaults to Auto, including in older careers. It prioritises skills with room to grow, giving extra weight to role skills. Choose a focus in Training or a player profile to override it until the skill reaches potential. Auto all clears personal overrides. Player growth still depends on age, trainer trait and potential.

Staff lists three applicants per job. Review the fee, weekly pay and effect before confirming. The head coach, analyst and mascot apply match bonuses to a copy of the lineup. The development coach improves training odds. The analyst reveals rival plans, and the scout lets you choose a position to find extra prospects in Academy. Scouting never signs a player. PR adds sponsorship, the assistant GM reduces signing and renewal fees, and the vendor crew earns match-day income. The mascot and wins increase sales. Staff remain employed across seasons until replaced or dismissed.

Watch draft runs ten bans and ten picks, three seconds each at 1×. Take control waits for your choices while opponents continue automatically. Select a role, page through eligible champions, then confirm. Undo my turn rewinds your last action and any later picks or bans. Return to auto resumes automatic choices. Skip to match keeps committed choices, fills the rest and opens the 3D broadcast. Instant result uses the same draft logic. Back to club saves draft progress. Reset unlocks squad and tactics. Once the match starts, the draft is final.

## Optional Unity presentation

In the combined Android build, watching a match opens the Unity viewer in the same app. Use Save & leave to keep the current match for later. To watch through the existing renderer, pause and tap Classic viewer. Detailed controls, installation and build checks are in [the Android integration notes](integration/README.md).

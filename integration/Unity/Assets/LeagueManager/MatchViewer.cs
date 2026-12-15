using System;
using UnityEngine;

namespace LeagueManager
{
    // Full-screen spectator. Only accepts a completed read-only timeline.
    public sealed class MatchViewer : MonoBehaviour
    {
        public event Action Closed;
        const float MinuteSeconds = 3.45f;
        readonly float[] rates = { .5f, 1, 2, 4 };
        MatchPacket match;
        ReplayStage stage;
        int index, rate = 1;
        float clock;
        bool paused, ended;
        bool logOpen;
        int logPage;
        string status;
        GUIStyle text, bold, button;
        Snapshot Frame => match.frames[index];
        float Duration => Frame.IsFight ? Frame.seconds : MinuteSeconds;
        int Last => match.frames.Length - 1;

#if UNITY_ANDROID && !UNITY_EDITOR
        readonly AndroidReplay owner = new AndroidReplay();
#endif

        void Start()
        {
#if UNITY_ANDROID && !UNITY_EDITOR
            Application.targetFrameRate = 60;
            Screen.sleepTimeout = SleepTimeout.NeverSleep;
            owner.Open(this);
#else
            if (match == null) LoadMatch(Resources.Load<TextAsset>("Fixture").text);
#endif
        }

        // Shared entry for Android and the editor preview. An invalid replacement is rejected
        // before any active replay is cleared. No career filename crosses this boundary.
        public void LoadMatch(string json)
        {
            var next = MatchPacket.Parse(json);
            if (stage == null) stage = gameObject.AddComponent<ReplayStage>();
            match = next;
            paused = false;
            Seek(0);
        }

        void Seek(int next)
        {
            logOpen = false;
            index = Mathf.Clamp(next, 0, Last);
            clock = 0;
            ended = false;
            RenderFrame();
        }

        void RenderFrame()
        {
            var f = Frame;
            stage.Draw(f, match.frames[Mathf.Max(0,index-1)], clock, Mathf.Clamp01(clock / Duration));
            status = f.headline;
            if (!f.IsFight) return;
            status = f.encounter == "fight" ? "Teamfight" : "Contest for " + f.encounter;
            foreach (var c in f.casts)
            {
                if (c.hit - c.duration > clock) continue;
                string actor = c.src == 10 ? f.encounter : f.players[c.src].name;
                string target = c.dst == 10 ? f.encounter : f.players[c.dst].name;
                status = actor + "    /    " + c.title + "    →    " + target;
            }
            if (clock >= f.casts[f.casts.Length-1].hit + .15f)
                status = match.teams[f.securedBy] + (f.IsObjective ? " secured " + f.encounter : " won the fight");
        }

        void Update()
        {
#if UNITY_ANDROID && !UNITY_EDITOR
            if (Input.GetKeyDown(KeyCode.Escape)) {
                if (logOpen) logOpen = false;
                else owner.Cancel();
                return;
            }
#endif
            if (paused || ended || logOpen || match == null) return;
            clock += Time.unscaledDeltaTime * rates[rate];
            while (clock >= Duration)
            {
                if (index == Last)
                {
                    Finish();
                    return;
                }
                clock -= Duration;
                index++;
            }
            RenderFrame();
        }

        void Finish()
        {
            index = Last;
            clock = Duration;
            ended = true;
            // A final fight may share the timestamp of the winning push.
            // Finish on the board, even if the last clip was a contest.
            var result = Frame.AsResult();
            stage.Draw(result, result, 0, 1);
            status = match.teams[match.winner] + "    /    Victory";
        }

        void NextClash()
        {
            for (int i = index + 1; i <= Last; i++)
                if (match.frames[i].IsFight) { Seek(i); return; }
            Finish();
        }

        void FightLog(Snapshot f)
        {
            Panel(new Rect(246,74,788,560));
            int seen = 0;
            while (seen < f.casts.Length && f.casts[seen].hit <= clock) seen++;
            int pages = Mathf.Max(1,(seen+7)/8);
            logPage = Mathf.Clamp(logPage,0,pages-1);
            GUI.Label(new Rect(256,86,766,43),$"Ability log    /    {logPage+1} of {pages}",bold);
            if (seen==0) GUI.Label(new Rect(265,220,750,50),"No abilities have landed yet.",text);
            for (int j=0; j<8; j++)
            {
                int i = seen - 1 - logPage*8 - j;
                if (i<0) break;
                var c=f.casts[i];
                string from=c.src==10?f.encounter:f.players[c.src].champion;
                string to=c.dst==10?f.encounter:f.players[c.dst].champion;
                string amount=c.ko?"KO":c.amount<0?"+"+(-c.amount):c.amount.ToString();
                if (GUI.Button(new Rect(263,137+j*52,754,48),
                    $"{c.hit:F2}s     {from}   /   {c.title}    →    {to}     {amount}",button))
                {
                    clock = Mathf.Max(0,c.hit-c.duration-.25f);
                    paused = logOpen = false;
                    RenderFrame();
                    return;
                }
            }
            if (logPage>0 && GUI.Button(new Rect(264,567,169,50),"Newer",button)) logPage--;
            if (GUI.Button(new Rect(455,567,370,50),"Close log",button)) logOpen=false;
            if (logPage+1<pages && GUI.Button(new Rect(847,567,169,50),"Older",button)) logPage++;
        }

        static void Panel(Rect r)
        {
            Color saved = GUI.color;
            GUI.color = new Color(.035f,.04f,.065f,.94f);
            GUI.DrawTexture(r,Texture2D.whiteTexture);
            GUI.color = saved;
        }

        void OnGUI()
        {
            if (match == null) return;
            if (text == null)
            {
                text = new GUIStyle(GUI.skin.label) { alignment = TextAnchor.MiddleCenter, fontSize = 17, richText = false };
                text.normal.textColor = new Color(.88f,.86f,.79f);
                bold = new GUIStyle(text) { fontStyle = FontStyle.Bold, fontSize = 22 };
                button = new GUIStyle(GUI.skin.button) { fontSize = 18, fontStyle = FontStyle.Bold };
            }

            var safe = Screen.safeArea;
            var old = GUI.matrix;
            float k = Mathf.Min(safe.width/1280f, safe.height/720f);
            GUI.matrix = Matrix4x4.TRS(new Vector3(safe.center.x-640*k, Screen.height-safe.center.y-360*k,0),
                                        Quaternion.identity, new Vector3(k,k,1));
            var f = Frame;
            // Do not announce a capture until the decisive cast actually lands.
            bool contested = !ended && f.IsFight && clock < f.casts[f.casts.Length-1].hit;
            var score = contested ? match.frames[Mathf.Max(0,index-1)] : f;
            Panel(new Rect(0,0,1280,62));
            GUI.Label(new Rect(498,2,284,28),"LEAGUE MANAGER",text);
            GUI.Label(new Rect(498,27,284,32),$"{f.time/60:00}:00",bold);
            for (int s=0; s<2; s++)
            {
                int x = s == 0 ? 8 : 1044;
                GUI.Label(new Rect(s*790,0,490,36),$"{match.teams[s]}    {score.kills[s]} K    {score.gold[s]:N0} gold",bold);
                GUI.Label(new Rect(s*790,32,490,26),$"Towers {score.towers[s]}     Dragon {score.dragons[s]}     Baron {score.barons[s]}",text);
                for (int j=0; j<5; j++)
                {
                    int slot = 5*s+j;
                    var p = score.players[slot];
                    int y = 116 + 90*j;
                    Panel(new Rect(x,y,228,78));
                    GUI.Label(new Rect(x,y+3,228,34),p.name,bold);
                    GUI.Label(new Rect(x,y+32,228,32),$"{p.champion}   {p.kills}/{p.deaths}/{p.assists}",text);
                    if (f.IsFight && !ended)
                    {
                        GUI.color = ReplayStage.Side(s);
                        GUI.DrawTexture(new Rect(x+10,y+65,208f*stage.Fraction(slot),4),Texture2D.whiteTexture);
                        GUI.color = Color.white;
                    }
                }
            }
            if (logOpen)
            {
                FightLog(f);
                GUI.matrix=old;
                return;
            }
            if (!ended && f.IsFight)
            {
                if (GUI.Button(new Rect(1051,65,215,46),"Ability log",button)) { logPage=0; logOpen=true; }
                if (f.IsObjective)
                {
                    Panel(new Rect(478,70,324,44));
                    GUI.Label(new Rect(478,70,324,32),$"{f.encounter.ToUpperInvariant()}   {stage.Fraction(10)*f.hp[10]:0} HP",text);
                    GUI.color = new Color(.86f,.69f,.37f);
                    GUI.DrawTexture(new Rect(488,103,304*stage.Fraction(10),5),Texture2D.whiteTexture);
                    GUI.color=Color.white;
                }
            }
            else if (!ended && GUI.Button(new Rect(1051,65,215,46),"Last fight",button))
            {
                for (int i=index-1; i>0; i--) if (match.frames[i].IsFight) { Seek(i); paused=false; break; }
            }
            Panel(new Rect(215,590,850,48));
            GUI.Label(new Rect(215,590,850,48),status,bold);
            Panel(new Rect(0,646,1280,74));
            if (GUI.Button(new Rect(12,656,154,54),ended?"Replay":paused?"Play":"Pause",button))
            {
                if (ended) { Seek(0); paused=false; }
                else paused = !paused;
            }
            if (GUI.Button(new Rect(178,656,112,54),rates[rate]+"×",button)) rate=(rate+1)%rates.Length;
            if (GUI.Button(new Rect(302,656,186,54),"Replay minute",button)) { Seek(index); paused=false; }
            if (GUI.Button(new Rect(500,656,186,54),"Next clash",button)) { NextClash(); paused=false; }
            if (GUI.Button(new Rect(698,656,157,54),"Result",button)) Finish();
            var step = GUI.HorizontalSlider(new Rect(884,675,362,28),index,0,Last);
            if (Mathf.RoundToInt(step)!=index) Seek(Mathf.RoundToInt(step));
            bool close = ended && Closed != null && GUI.Button(new Rect(516,80,248,52),"Back to club",button);
#if UNITY_ANDROID && !UNITY_EDITOR
            if (!ended && GUI.Button(new Rect(20,66,201,45),"Save & leave",button)) owner.Cancel();
            if (paused && !ended && GUI.Button(new Rect(19,571,203,50),"Classic viewer",button)) owner.Classic();
#endif
            GUI.matrix=old;
            if (close) Closed?.Invoke();
        }
    }
}

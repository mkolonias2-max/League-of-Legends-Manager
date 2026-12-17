using System;
using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    // MatchPacket is read-only. Only the manager can commit a career result.
    public sealed class MatchViewer : MonoBehaviour
    {
        public event Action Closed, Abandoned;
        public Func<int,int,string> Coach;
        string coachError;
        int NextCall=>Coach==null||match.coachingVersion!=1?int.MaxValue:
            match.coachFirst==0?NativeCareer.CoachingMinutes[0]:match.coachSecond==0?NativeCareer.CoachingMinutes[1]:int.MaxValue;
        bool AtCall=>!ended&&index==NextCall&&clock>=Duration;
        const float MinuteSeconds=5.3f;
        readonly float[] rates={.5f,1,2,4};
        readonly string[] captions={"0.5x","1x","2x","4x"};
        readonly Rect[] tags=new Rect[10];
        MatchPacket match;
        Snapshot result;
        ReplayStage stage;
        Soundscape sound;
        int index,rate=1,logPage;
        float clock;
        bool paused,ended,logOpen,lineups,hidden,dragging,orbitGesture;
        string status;
        GUIStyle label;
        Font font;
        Snapshot Frame=>match.frames[index];
        Snapshot Previous=>match.frames[Max(0,index-1)];
        float Duration=>Frame.IsFight?Frame.seconds:MinuteSeconds;
        int Last=>match.frames.Length-1;
        float Decisive=>Frame.casts[Frame.casts.Length-1].hit;
        float w,h,k,ox,oy;
        readonly Color ink=new Color(.025f,.039f,.069f,.94f), silver=new Color(.69f,.754f,.806f),
            ivory=new Color(.968f,.943f,.872f), gold=new Color(.934f,.762f,.476f),
            edge=new Color(.41f,.531f,.618f,.34f);

        void Start()
        {
            Application.targetFrameRate=60;
            Screen.sleepTimeout=SleepTimeout.NeverSleep;
            QualitySettings.antiAliasing=4;
#if UNITY_EDITOR
            if(match==null)LoadMatch(Resources.Load<TextAsset>("Fixture").text);
#endif
        }

        public void LoadMatch(string json)
        {
            var next=MatchPacket.Parse(json);
            if(stage!=null)
            {
                stage.gameObject.SetActive(false);Destroy(stage.gameObject);
            }
            stage=WorldArt.Node("Broadcast studio",transform).gameObject.AddComponent<ReplayStage>();
            stage.Prepare(next);
            stage.Bloom=PlayerPrefs.GetInt("lm.bloom",1)!=0;
            if(sound==null){sound=gameObject.AddComponent<Soundscape>();sound.Prepare();}
            match=next;result=match.frames[Last].AsResult();
            paused=lineups=hidden=false;
            Seek(next.coachSecond>0?NativeCareer.CoachingMinutes[1]+1:next.coachFirst>0?NativeCareer.CoachingMinutes[0]+1:0);
        }

        void Seek(int next,float at=0)
        {
            ended=logOpen=false;
            if(next>NextCall)
            {
                index=NextCall;clock=Duration;hidden=lineups=paused=false;
            }
            else{index=Clamp(next,0,Last);clock=Clamp(at,0,Duration);}
            sound.Silence();
            RenderFrame();
        }
        void RenderFrame()
        {
            if(ended){stage.Draw(result,result,0,1);return;}
            var f=Frame;
            stage.Draw(f,Previous,clock,Clamp01(clock/Duration));
            status=f.headline;
            if(!f.IsFight)return;
            status=f.IsObjective?"Contest for "+f.encounter:"Teamfight";
            foreach(var c in f.casts)
            {
                if(c.hit-c.duration>clock)continue;
                string actor=c.src==10?f.encounter:f.players[c.src].name;
                string victim=c.dst==10?f.encounter:f.players[c.dst].name;
                status=actor+"     /     "+c.title+"     /     "+victim;
            }
            if(clock>=Decisive+.11f)
                status=match.teams[f.securedBy]+(f.IsObjective?(f.objectiveStolen?" stole ":" secured ")+f.encounter:" won the fight");
        }
        void Finish()
        {
            if(NextCall<=Last){Seek(NextCall+1);return;}
            index=Last;clock=Duration;ended=true;hidden=logOpen=paused=false;
            sound.Silence();sound.Result();
            RenderFrame();
            status=match.teams[match.winner]+"   /   Victory";
        }
        void NextClash()
        {
            for(int i=index+1;i<=Last;i++)if(match.frames[i].IsFight){Seek(i);return;}
            Finish();
        }
        void LastClash()
        {
            for(int i=ended?index:index-1;i>=0;i--)
                if(match.frames[i].IsFight){Seek(i);paused=false;return;}
            Seek(0);
        }
        void Update()
        {
            if(match==null)return;
            if(Input.GetKeyDown(KeyCode.Escape))
            {
                if(hidden)hidden=false;
                else if(logOpen)logOpen=false;
                else if(lineups)lineups=false;
                else if(ended)Closed?.Invoke();
                else Abandoned?.Invoke();
                return;
            }
            if(logOpen||AtCall)return;
            bool moved=HandleCamera();
            if(paused||ended){if(moved)RenderFrame();return;}
            float before=clock;
            float dt=Min(.12f,Time.unscaledDeltaTime);
            float scale=rates[rate];
            if(Frame.IsFight && scale<=1 && clock>Decisive-.323f && clock<Decisive+.483f)scale*=.559f;
            clock+=dt*scale;
            sound.Tick(Frame,before,clock);
            if(clock>=Duration)
            {
                if(index==Last){Finish();return;}
                if(index==NextCall){clock=Duration;hidden=lineups=false;sound.Silence();RenderFrame();return;}
                clock-=Duration;index++;
            }
            RenderFrame();
        }

        bool HandleCamera()
        {
            if(Input.touchCount>=2)
            {
                orbitGesture=true;
                var a=Input.GetTouch(0);var b=Input.GetTouch(1);
                float zoom=((a.position-a.deltaPosition)-(b.position-b.deltaPosition)).magnitude/
                    Max(1,(a.position-b.position).magnitude);
                dragging=false;
                if(zoom>.55f && zoom<1.6f)stage.Orbit(0,0,zoom);
                return true;
            }
            if(Input.touchCount==1)
            {
                var finger=Input.GetTouch(0);
                if(finger.phase==TouchPhase.Began) orbitGesture=false;
                if(finger.phase==TouchPhase.Began)dragging=hidden ||
                    (finger.position.y>Screen.height*.217f && finger.position.y<Screen.height*.748f);
                if(dragging && finger.phase==TouchPhase.Moved)
                {
                    orbitGesture=true;
                    stage.Orbit(-finger.deltaPosition.x*172/Screen.width,finger.deltaPosition.y*91/Screen.height,1);
                    return true;
                }
                return false;
            }
#if UNITY_EDITOR
            float wheel=Input.mouseScrollDelta.y;
            if(Input.GetMouseButton(1)||Abs(wheel)>.01f)
            {
                stage.Orbit(-Input.GetAxis("Mouse X")*4,Input.GetAxis("Mouse Y")*3,Pow(.883f,wheel));return true;
            }
#endif
            return false;
        }

        void Fill(Rect area,Color color)
        {
            if(Event.current.type!=EventType.Repaint || area.width<=0 || area.height<=0)return;
            var saved=GUI.color;GUI.color=color;
            GUI.DrawTexture(area,Texture2D.whiteTexture);GUI.color=saved;
        }
        void Type(Rect area,string value,int size,Color color,TextAnchor anchor=TextAnchor.MiddleCenter)
        {
            if(Event.current.type!=EventType.Repaint)return;
            label.alignment=anchor;label.fontSize=size;label.normal.textColor=color;
            GUI.Label(area,value,label);
        }
        bool Key(Rect r,string value,bool accent=false,bool active=true)
        {
            var c=accent?gold:ivory;
            Fill(r,accent?new Color(.179f,.135f,.093f,.956f):new Color(.063f,.09f,.129f,.966f));
            Fill(new Rect(r.x,r.y,r.width,1.53f),accent?gold:edge);
            Type(r,value,21,active?c:silver);
            return active && GUI.Button(r,GUIContent.none,GUIStyle.none);
        }
        Vector2 Project(Vector3 point)=>new Vector2((point.x-ox)/k,(Screen.height-point.y-oy)/k);

        void Floating(Snapshot f)
        {
            if(!f.IsFight || ended || Event.current.type!=EventType.Repaint)return;
            int n=0;
            for(int i=0;i<10;i++)
            {
                var screen=stage.LabelAt(i);
                if(screen.z<.1f || stage.Health(i)==0)continue;
                var p=Project(screen);
                if(p.x<12||p.x>w-12||p.y<59||p.y>h-110)continue;
                float width=98;
                var r=new Rect(Clamp(p.x-width*.5f,5,w-width-5),p.y-27,width,26);
                for(int pass=0;pass<4;pass++)
                {
                    bool ok=true;
                    for(int j=0;j<n;j++)
                        if(r.Overlaps(tags[j])){r.y=tags[j].y-28;ok=false;break;}
                    if(ok)break;
                }
                if(r.y<70 || (r.y<121&&Abs(r.center.x-w*.5f)<186))continue;
                tags[n++]=r;Fill(r,new Color(.009f,.023f,.048f,.825f));
                Type(new Rect(r.x,r.y-1,width,22),f.players[i].champion,16,ivory);
                Fill(new Rect(r.x+3,r.y+21,(width-6)*stage.Fraction(i),3.49f),ReplayStage.Side(i/5));
            }
            for(int i=0;i<f.casts.Length;i++)
            {
                var c=f.casts[i]; float age=clock-c.hit;
                if(age<0||age>.894f||c.amount==0)continue;
                var p=Project(stage.HitAt(c.dst));
                var rect=new Rect(p.x-49+(i%3-1)*32,p.y-27-82*age,98,36);
                int fontSize=c.ko?32:25;
                var tone=c.amount<0?Elemental.Hue("heal"):c.ko?gold:ivory;
                tone.a=Clamp01((.89f-age)*4.81f);
                string num=c.ko?"KO":c.amount<0?"+"+(-c.amount):c.amount.ToString();
                Type(rect,num,fontSize,new Color(0,0,0,tone.a));rect.y-=2;Type(rect,num,fontSize,tone);
            }
        }

        static readonly string[] MapRoles={"T","J","M","A","S"};
        static readonly string[] LaneNames={"TOP","MID","BOT"};
        Texture2D riftMap;
        bool attemptedMap;
        void BroadcastMap(Snapshot score,bool battle)
        {
            if(Event.current.type!=EventType.Repaint || lineups || logOpen || ended)return;
            if(!attemptedMap){attemptedMap=true;riftMap=Resources.Load<Texture2D>("LeagueRiftMap");}
            const float size=158;
            var frame=new Rect(w-size-13,h-size-142,size,24+size);
            var map=new Rect(frame.x+5,frame.y+25,size-10,size-10);
            Fill(frame,new Color(.016f,.035f,.055f,.97f));
            Fill(new Rect(frame.x,frame.y,frame.width,2),gold);
            Type(new Rect(frame.x+8,frame.y+3,frame.width-16,20),battle?"FIGHT LOCATION":"TACTICAL MAP",14,silver,TextAnchor.MiddleLeft);
            Fill(map,new Color(.055f,.165f,.147f));
            if(riftMap)GUI.DrawTexture(map,riftMap,ScaleMode.StretchToFill);
            else
            {
                var lane=new Color(.37f,.47f,.36f,.42f);
                Fill(new Rect(map.x+8,map.y+8,map.width-16,2),lane);
                Fill(new Rect(map.x+8,map.yMax-10,map.width-16,2),lane);
                Fill(new Rect(map.x+8,map.y+8,2,map.height-16),lane);
                Fill(new Rect(map.xMax-10,map.y+8,2,map.height-16),lane);
                for(int i=1;i<12;i++)
                {
                    float t=i/12f;
                    Fill(new Rect(Lerp(map.x+9,map.xMax-9,t),Lerp(map.yMax-9,map.y+9,t),2,2),lane);
                }
            }
            DotOnMap(map,new Vector3(-16,0,-16),ReplayStage.Side(0),16,"");
            DotOnMap(map,new Vector3(16,0,16),ReplayStage.Side(1),16,"");
            for(int side=0;side<2;side++)for(int lane=0;lane<3;lane++)for(int j=0;j<3;j++)
            {
                if(score.laneTowers[(1-side)*3+lane]>j)continue;
                Color tower=ReplayStage.Side(side);tower.a=.6f;
                DotOnMap(map,stage.TowerPosition(side*9+lane*3+j),tower,4,"");
            }
            if(battle)
            {
                Vector3 point=Frame.encounter=="dragon"?new Vector3(7.433f,0,-7.433f):
                    Frame.encounter=="baron"?new Vector3(-7.433f,0,7.433f):
                    Frame.lane==0?new Vector3(-15,0,14):Frame.lane==2?new Vector3(14,0,-15):Vector3.zero;
                DotOnMap(map,point,gold,20,"!");
            }
            else
            {
                for(int i=0;i<10;i++)
                    DotOnMap(map,stage.FieldPosition(i),ReplayStage.Side(i/5),13,MapRoles[i%5]);
            }
        }
        void DotOnMap(Rect bounds,Vector3 position,Color color,float diameter,string glyph)
        {
            float x=Lerp(bounds.x,bounds.xMax,InverseLerp(-20,20,position.x));
            float y=Lerp(bounds.yMax,bounds.y,InverseLerp(-20,20,position.z));
            var dot=new Rect(x-diameter*.5f,y-diameter*.5f,diameter,diameter);
            Fill(new Rect(dot.x-1,dot.y-1,dot.width+2,dot.height+2),ink);
            Fill(dot,color);
            if(glyph.Length>0)Type(dot,glyph,11,ink);
        }
        void Momentum(Snapshot score)
        {
            float gap=(score.gold[0]-score.gold[1])/1000f;
            float mid=w*.5f;
            var card=new Rect(mid-127,70,254,31);
            Fill(card,ink);
            Fill(new Rect(card.x,card.yMax-3,card.width,3),edge);
            float amount=Clamp01(Abs(gap)/8)*card.width*.5f;
            if(amount>0)Fill(new Rect(gap>=0?mid-amount:mid,card.yMax-3,amount,3),ReplayStage.Side(gap>=0?0:1));
            Type(card,Abs(gap)<.05f?"GOLD EVEN":match.teams[gap>=0?0:1]+"  +"+Abs(gap).ToString("0.0")+"k GOLD",16,Abs(gap)<.05f?silver:ReplayStage.Side(gap>=0?0:1));
        }
        void EventStinger(bool battle)
        {
            if(ended || lineups || !battle)return;
            bool stolen=Frame.objectiveStolen&&clock>=Decisive+.11f&&clock<Decisive+1.36f;
            if(clock>1.45f&&!stolen)return;
            bool objective=Frame.IsObjective;
            Color flare=objective?Elemental.Hue(Frame.encounter=="dragon"?"fire":"void"):gold;
            float opacity=stolen?Clamp01((Decisive+1.36f-clock)*3):Clamp01(Min(clock*8,(1.45f-clock)*3));
            if(stolen)flare=ReplayStage.Side(Frame.securedBy);
            var stripe=new Rect(0,h*.205f,w,3);
            Color line=flare;line.a=opacity*.75f;
            Fill(stripe,line);
            Fill(new Rect(0,stripe.y+3,w,53),new Color(.013f,.024f,.043f,opacity*.88f));
            flare.a=opacity;
            Type(new Rect(0,stripe.y+5,w,48),stolen?match.teams[Frame.securedBy]+" STOLE "+Frame.encounter.ToUpperInvariant():objective?(Frame.encounter=="dragon"?"DRAGON CONTEST":"BARON CONTEST"):"TEAMFIGHT  /  "+(Frame.lane>=0&&Frame.lane<3?LaneNames[Frame.lane]:"RIVER"),29,flare);
        }

        void Score(Snapshot score,bool active)
        {
            float mid=w*.5f;
            Fill(new Rect(-ox/k,-oy/k,Screen.width/k,65+oy/k),ink);
            Fill(new Rect(0,64,w,1),edge);
            Type(new Rect(mid-86,4,172,20),"L E A G U E   M A N A G E R",14,gold);
            int seconds=Frame.time;
            if(!ended && !Frame.IsFight && index<Last)seconds+=Clamp(FloorToInt(clock/MinuteSeconds*60),0,59);
            Type(new Rect(mid-82,19,164,45),$"{seconds/60:00}:{seconds%60:00}",34,ivory);
            for(int s=0;s<2;s++)
            {
                Color team=ReplayStage.Side(s);
                float x=s==0?mid-487:mid+147;
                var align=s==0?TextAnchor.MiddleRight:TextAnchor.MiddleLeft;
                Type(new Rect(x,1,340,36),match.teams[s],27,team,align);
                Type(new Rect(x,32,340,28),
                    $"{score.gold[s]/1000f:0.0}k gold    /    {score.towers[s]} towers    /    {score.dragons[s]} dragons    /    {score.barons[s]} barons",17,silver,align);
                float left=s==0?mid-141:mid+87;
                Type(new Rect(left,1,54,59),score.kills[s].ToString(),38,ivory);
                Fill(new Rect(s==0?0:mid+86,63,mid-86,2),team);
            }
            if(!active)return;
            if(!ended && Abandoned!=null && Key(new Rect(4,6,134,51),"Save & leave"))Abandoned.Invoke();
            if(Key(new Rect(w-138,6,134,51),stage.Following?"Unfollow":"Close-up",stage.Following))
            {
                if(stage.Following){stage.ToggleView();RenderFrame();}
                else {stage.Focus(2);lineups=true;RenderFrame();}
            }
        }

        void Lineups(Snapshot score,bool battle,bool active)
        {
            for(int i=0;i<10;i++)
            {
                int s=i/5;
                var p=score.players[i];
                float x=s==0?6:w-204,y=146+(i%5)*76;
                var color=ReplayStage.Side(s);
                Fill(new Rect(x,y,198,71),ink);Fill(new Rect(x,y,3,69),color);
                Type(new Rect(x+3,y,192,34),p.name,23,ivory);
                Type(new Rect(x+3,y+31,192,29),$"{p.champion}   {p.kills}/{p.deaths}/{p.assists}",18,silver);
                if(battle)Fill(new Rect(x+8,y+62,182*stage.Fraction(i),4),color);
                if(stage.Selected==i)Fill(new Rect(x,y,198,2),gold);
                if(active && GUI.Button(new Rect(x,y,198,71),GUIContent.none,GUIStyle.none))
                {
                    stage.Focus(i);lineups=false;RenderFrame();
                }
            }
        }

        void Log(Snapshot f)
        {
            float left=(w-808)*.5f,top=(h-562)*.5f;
            Fill(new Rect(0,0,w,h),new Color(.01f,.019f,.04f,.54f));
            Fill(new Rect(left,top,808,562),ink);
            int n=0;
            while(n<f.casts.Length && f.casts[n].hit<=clock)n++;
            int pages=Max(1,(n+7)/8);logPage=Clamp(logPage,0,pages-1);
            Type(new Rect(left,top+4,808,42),$"ABILITY LOG    /    {logPage+1} OF {pages}    /    TAP TO REPLAY",20,gold);
            if(n==0)Type(new Rect(left,top+210,808,60),"No hits have landed yet.",23,ivory);
            for(int j=0;j<8;j++)
            {
                int i=n-1-logPage*8-j;
                if(i<0)break;
                var c=f.casts[i];
                string from=c.src==10?f.encounter:f.players[c.src].champion;
                string to=c.dst==10?f.encounter:f.players[c.dst].champion;
                string amount=c.ko?"KO":c.amount<0?"+"+(-c.amount):c.amount.ToString();
                var row=new Rect(left+17,top+52+j*54,774,49);
                if(Key(row,$"{c.hit:0.00}s      {from}    /    {c.title}    /    {to}      {amount}"))
                {
                    Seek(index,Max(0,c.hit-c.duration-.29f));paused=false;return;
                }
                Fill(new Rect(row.x,row.y,5,row.height),Elemental.Hue(c.fx));
            }
            if(logPage>0 && Key(new Rect(left+17,top+494,175,53),"Newer"))logPage--;
            if(Key(new Rect(left+202,top+494,404,53),"Close log",true))logOpen=false;
            if(logPage+1<pages && Key(new Rect(left+616,top+494,175,53),"Older"))logPage++;
        }

        void Controls(bool battle)
        {
            float center=w*.5f;
            string camera=stage.Following?"Follow":stage.Mode==ReplayStage.View.Director?"Director":stage.Mode==ReplayStage.View.Wide?"Wide":"Orbit";
            if(Key(new Rect(4,73,125,48),camera)){stage.ToggleView();RenderFrame();}
            if(Key(new Rect(134,73,119,48),sound.Muted?"Unmute":"Mute"))sound.Mute(!sound.Muted);
            if(Key(new Rect(w-130,73,126,48),"Hide HUD"))hidden=true;
            if(Key(new Rect(w-278,73,143,48),battle?"Ability log":"Last fight"))
            {
                if(battle){logPage=0;logOpen=true;return;}
                LastClash();return;
            }
            if(ended)
            {
                Type(new Rect(center-240,69,480,54),match.teams[match.winner]+"   /   VICTORY",27,ReplayStage.Side(match.winner));
            }
            else if(battle)
            {
                var r=new Rect(center-153,70,306,47);Fill(r,ink);
                if(Frame.IsObjective)
                {
                    Type(new Rect(r.x,r.y,306,36),Frame.encounter.ToUpperInvariant()+"      "+stage.Health(10)+" HP",22,gold);
                    Fill(new Rect(r.x+9,r.y+37,288,5),edge);
                    Fill(new Rect(r.x+9,r.y+37,288*stage.Fraction(10),5),gold);
                }
                else Type(r,"T E A M F I G H T",20,gold);
            }
            if(paused && !ended)
            {
                if(Key(new Rect(4,h-169,192,50),stage.Bloom?"Glow on":"Glow off"))
                {
                    stage.Bloom=!stage.Bloom;PlayerPrefs.SetInt("lm.bloom",stage.Bloom?1:0);
                }

            }
            var lower=new Rect(210,h-158,w-420,42);
            Fill(lower,new Color(.018f,.035f,.055f,.831f));
            Type(lower,lineups?"Tap a player to follow them":status,ended?28:22,ended?gold:ivory);
            Fill(new Rect(-ox/k,h-110,Screen.width/k,Screen.height/k-h+110),ink);
            var seek=new Rect(21,h-111,w-42,41);
            Fill(new Rect(seek.x,seek.y+19,seek.width,3),edge);
            float completed=ended?1:(index+clock/Duration)/match.frames.Length;
            Fill(new Rect(seek.x,seek.y+19,seek.width*completed,3),gold);
            for(int i=0;i<=Last;i++)
            {
                if(!match.frames[i].IsFight)continue;
                float x=seek.x+seek.width*i/match.frames.Length;
                Fill(new Rect(x,seek.y+12,4,16),match.frames[i].IsObjective?gold:silver);
            }
            Fill(new Rect(seek.x+seek.width*completed-4,seek.y+10,8,21),ivory);
            var ev=Event.current;
            if(ev.type==EventType.MouseDown && seek.Contains(ev.mousePosition))
            {
                float pos=Clamp01((ev.mousePosition.x-seek.x)/seek.width)*match.frames.Length;
                int at=Min(Last,FloorToInt(pos));
                var to=match.frames[at];
                Seek(at,(pos-at)*(to.IsFight?to.seconds:MinuteSeconds));ev.Use();return;
            }
            float button=(w-44)/6;
            float y=h-67;
            if(Key(new Rect(7,y,button,58),ended?"Replay":paused?"Play":"Pause",true))
            {
                if(ended){Seek(0);paused=false;}
                else{paused=!paused;if(paused)sound.Silence();}
            }
            if(Key(new Rect(13+button,y,button,58),captions[rate]))rate=(rate+1)%rates.Length;
            if(Key(new Rect(19+button*2,y,button,58),battle?"Replay clash":"Replay minute")){Seek(index);paused=false;}
            if(Key(new Rect(25+button*3,y,button,58),"Next clash")){NextClash();paused=false;}
            if(Key(new Rect(31+button*4,y,button,58),lineups?"Hide players":"Players"))lineups=!lineups;
            if(Key(new Rect(37+button*5,y,button,58),ended?(Closed==null?"Restart":"Back to club"):"Result",ended))
            {
                if(ended){if(Closed!=null)Closed.Invoke();else Seek(0);}
                else Finish();
            }
        }
        void CoachingPanel()
        {
            var f=Frame;float width=Min(940,w-36),left=(w-width)*.5f,top=(h-490)*.5f;
            Fill(new Rect(0,0,w,h),new Color(.015f,.025f,.045f,.8f));
            var card=new Rect(left,top,width,490);
            Fill(card,ink);Fill(new Rect(left,top,width,4),gold);
            Type(new Rect(left+25,top+14,width-50,50),"COACHING CALL  /  "+index+":00",32,gold,TextAnchor.MiddleLeft);
            string score=match.teams[0]+" "+f.kills[0]+"–"+f.kills[1]+" "+match.teams[1]
                +"    GOLD "+(f.gold[0]/1000f).ToString("F1")+"k / "+(f.gold[1]/1000f).ToString("F1")+"k"
                +"    TOWERS "+f.towers[0]+" / "+f.towers[1];
            Type(new Rect(left+25,top+72,width-50,42),score,25,ivory,TextAnchor.MiddleLeft);
            Type(new Rect(left+25,top+112,width-50,36),"Your call changes the rest of play, not the score so far.",24,silver,TextAnchor.MiddleLeft);
            for(int i=0;i<NativeCareer.CoachingCalls.Length;i++)
            {
                var row=new Rect(left+25,top+161+i*70,width-50,60);
                Fill(row,new Color(.07f,.13f,.20f,.97f));
                Type(new Rect(row.x+18,row.y,225,row.height),NativeCareer.CoachingCalls[i],25,ivory,TextAnchor.MiddleLeft);
                Type(new Rect(row.x+251,row.y,row.width-265,row.height),NativeCareer.CoachingDetails[i],22,silver,TextAnchor.MiddleLeft);
                if(GUI.Button(row,GUIContent.none,GUIStyle.none))
                {
                    try
                    {
                        var updated=MatchPacket.Parse(Coach(index,i+1));
                        match=updated;result=match.frames[Last].AsResult();coachError=null;
                        Seek(index+1);
                    }
                    catch(Exception){coachError="Could not save this call. Try again or return to the club.";}
                    return;
                }
            }
            if(!string.IsNullOrEmpty(coachError))Type(new Rect(left+25,top+448,width-50,34),coachError,21,silver);
        }
        void OnGUI()
        {
            if(match==null)return;
            if(label==null)
            {
                font=Resources.Load<Font>("LeagueType");
                label=new GUIStyle(GUI.skin.label) {richText=false,wordWrap=false,clipping=TextClipping.Clip,padding=new RectOffset()};
                if(font)label.font=font;
            }
            Rect safe=Screen.safeArea;
            if(safe.width<1||safe.height<1)return;
            k=Min(safe.width/1280f,safe.height/720f);
            w=safe.width/k;h=safe.height/k;ox=safe.x;oy=Screen.height-safe.yMax;
            var saved=GUI.matrix;
            GUI.matrix=Matrix4x4.TRS(new Vector3(ox,oy,0),Quaternion.identity,new Vector3(k,k,1));
            if(AtCall)CoachingPanel();
            else if(hidden)
            {
                if(GUI.Button(new Rect(0,0,w,h),GUIContent.none,GUIStyle.none) && !orbitGesture)hidden=false;
            }
            else
            {
                bool battle=!ended && Frame.IsFight;
                Snapshot score=battle && clock<Decisive?Previous:Frame;
                Floating(Frame);Score(score,!logOpen);
                if(!logOpen){BroadcastMap(score,battle);if(!battle&&!ended)Momentum(score);EventStinger(battle);}
                if(lineups)Lineups(score,battle,!logOpen);
                if(logOpen)Log(Frame);else Controls(battle);
            }
            GUI.matrix=saved;
        }
    }
}

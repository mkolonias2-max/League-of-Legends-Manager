using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEngine;
using UnityEngine.UI;
using UnityEngine.EventSystems;

namespace LeagueManager
{
    // Native Unity Canvas UI: safe-area aware, resolution independent, scrollable by
    // touch, and with no Android host activity or external game engine.
    public sealed class NativeManager : MonoBehaviour
    {
        NativeCareer career;
        Canvas canvas;RectTransform safe,nav,header,body,content;
        ScrollRect scroll;
        Camera lobby;
        GameObject lobbyRig;
        Font font;
        Sprite gradient,solid;
        readonly Color bg=new Color(.025f,.045f,.076f),panel=new Color(.054f,.087f,.132f,.98f),
            raised=new Color(.084f,.137f,.193f),text=new Color(.92f,.95f,.97f),muted=new Color(.57f,.69f,.78f),
            gold=new Color(.96f,.75f,.39f),cyan=new Color(.28f,.83f,.94f),red=new Color(.98f,.38f,.37f),green=new Color(.32f,.86f,.61f);
        readonly string[] pages={"Overview","Squad","Free agents","Academy","Training","Tactics","Staff","Standings","History"};
        readonly string[] styles={"Vanguard","Fighter","Duelist","Assassin","Control","Poke","Carry","Enchanter"};
        string page="Saves",message="",region="All",search="";
        int slot=1,roleFilter=-1,staffRole=0,draftRole=0,sortMode=0,profileId=-1;
        string customName="",customTag="",customRegion="LCK",importPath="";
        MatchViewer viewer;bool watching;
        Rect lastSafe;
        float reveal=1;
        CanvasGroup sectionFade;
        readonly List<UnityEngine.Object> owned=new List<UnityEngine.Object>();
        void Start()
        {
            Application.targetFrameRate=60;Screen.sleepTimeout=SleepTimeout.NeverSleep;
            QualitySettings.antiAliasing=4;
            font=Resources.Load<Font>("LeagueType");
            if(!font)font=Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            career=new NativeCareer();
            CreateLobby();CreateCanvas();Show("Saves");
        }
        void Update()
        {
            if(canvas&&lastSafe!=Screen.safeArea)ApplySafe();
            if(sectionFade&&reveal<1){reveal=Mathf.Min(1,reveal+Time.unscaledDeltaTime*7);sectionFade.alpha=Mathf.SmoothStep(0,1,reveal);}
            if(Input.GetKeyDown(KeyCode.Escape)&&!watching)
            {
                if(page=="Saves")return;
                if(page=="Club selection"||page=="Create club")Show("Saves");
                else if(page=="Overview")Show("Saves");else Show("Overview");
            }
        }
        void OnDestroy(){foreach(var o in owned)if(o)Destroy(o);}
        void ApplySafe()
        {
            lastSafe=Screen.safeArea;
            safe.anchorMin=new Vector2(lastSafe.xMin/Screen.width,lastSafe.yMin/Screen.height);
            safe.anchorMax=new Vector2(lastSafe.xMax/Screen.width,lastSafe.yMax/Screen.height);safe.offsetMin=safe.offsetMax=Vector2.zero;
        }
        Sprite Texture(bool ramp)
        {
            int n=ramp?96:2;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);
            var pix=new Color[n*n];
            for(int y=0;y<n;y++)for(int x=0;x<n;x++)
            {float t=ramp?Mathf.Clamp01(.75f*y/(n-1f)+.25f*x/(n-1f)):1;pix[y*n+x]=new Color(Mathf.Lerp(.51f,1,t),Mathf.Lerp(.62f,1,t),Mathf.Lerp(.78f,1,t),1);}
            tex.SetPixels(pix);tex.Apply();var sprite=Sprite.Create(tex,new Rect(0,0,n,n),new Vector2(.5f,.5f));owned.Add(tex);owned.Add(sprite);return sprite;
        }
        RectTransform Node(Transform p,string name)
        {var o=new GameObject(name,typeof(RectTransform));o.transform.SetParent(p,false);return (RectTransform)o.transform;}
        static void Stretch(RectTransform r,float l=0,float b=0,float rr=0,float t=0)
        {r.anchorMin=Vector2.zero;r.anchorMax=Vector2.one;r.offsetMin=new Vector2(l,b);r.offsetMax=new Vector2(-rr,-t);}
        static void Fixed(RectTransform r,float x,float y,float w,float h)
        {r.anchorMin=r.anchorMax=new Vector2(0,1);r.pivot=new Vector2(0,1);r.anchoredPosition=new Vector2(x,-y);r.sizeDelta=new Vector2(w,h);}
        Image ImageOn(RectTransform r,Color color,bool ramp=false)
        {var im=r.gameObject.AddComponent<Image>();im.sprite=ramp?gradient:solid;im.color=color;im.raycastTarget=false;return im;}
        RectTransform Box(Transform p,string name,Color color,bool ramp=false)
        {var r=Node(p,name);ImageOn(r,color,ramp);return r;}
        Text Type(Transform p,string value,int size,Color color,TextAnchor anchor=TextAnchor.MiddleLeft)
        {
            var r=Node(p,"Text");var t=r.gameObject.AddComponent<Text>();t.font=font;t.text=value;t.fontSize=size;t.color=color;t.alignment=anchor;
            t.horizontalOverflow=HorizontalWrapMode.Wrap;t.verticalOverflow=VerticalWrapMode.Truncate;t.raycastTarget=false;return t;
        }
        Text Caption(Transform p,string value,int size,Color color,int height=0)
        {var t=Type(p,value,size,color);Layout(t.rectTransform,height>0?height:size+12);return t;}
        static LayoutElement Layout(RectTransform r,float height,float width=-1,float flex=0)
        {var e=r.gameObject.AddComponent<LayoutElement>();e.preferredHeight=height;e.minHeight=height;if(width>=0){e.preferredWidth=width;e.minWidth=width;}else if(flex>0){e.preferredWidth=0;e.minWidth=0;}e.flexibleWidth=flex;return e;}
        VerticalLayoutGroup Column(RectTransform r,float spacing=12,int padding=0)
        {
            var g=r.gameObject.AddComponent<VerticalLayoutGroup>();g.padding=new RectOffset(padding,padding,padding,padding);g.spacing=spacing;g.childControlHeight=true;g.childControlWidth=true;g.childForceExpandHeight=false;g.childForceExpandWidth=true;return g;
        }
        HorizontalLayoutGroup Row(RectTransform r,float spacing=10,int padding=0)
        {
            var g=r.gameObject.AddComponent<HorizontalLayoutGroup>();g.padding=new RectOffset(padding,padding,padding,padding);g.spacing=spacing;g.childControlHeight=true;g.childControlWidth=true;g.childForceExpandHeight=true;g.childForceExpandWidth=false;return g;
        }
        RectTransform Line(Transform p,int height=64,Color? color=null,int padding=12)
        {var r=Box(p,"Row",color??panel);Layout(r,height);Row(r,10,padding);return r;}
        void Gap(Transform p,int h=12){var r=Node(p,"Space");Layout(r,h);}
        void Rule(Transform p){var r=Box(p,"Rule",new Color(.25f,.42f,.52f,.5f));Layout(r,1);}
        void Label(Transform p,string value,int width=-1,int size=24,Color? color=null,float flex=0)
        {var t=Type(p,value,size,color??text);Layout(t.rectTransform,28,width,flex);}
        Button Key(Transform p,string value,Action action,int width=-1,int height=54,bool accent=false,bool active=true)
        {
            var r=Box(p,value,accent?new Color(.31f,.23f,.115f):raised,true);var im=r.GetComponent<Image>();im.raycastTarget=true;Layout(r,height,width,width<0?1:0);
            var button=r.gameObject.AddComponent<Button>();button.targetGraphic=im;button.interactable=active;
            var colors=button.colors;colors.normalColor=Color.white;colors.highlightedColor=new Color(1.2f,1.2f,1.2f);colors.pressedColor=new Color(.68f,.83f,.92f);colors.disabledColor=new Color(.43f,.48f,.55f);button.colors=colors;
            var label=Type(r,value,23,accent?gold:text,TextAnchor.MiddleCenter);Stretch(label.rectTransform,7,3,7,3);
            button.onClick.AddListener(()=>Run(action));return button;
        }
        void Run(Action a)
        {try{message="";a();}catch(Exception e){Debug.LogException(e);message=e.Message;Show(page,false);}}
        void Field(Transform p,string title,string value,Action<string> changed,int limit=0)
        {
            var r=Line(p,67);Label(r,title,175,22,muted);
            var field=Box(r,title,raised);Layout(field,52,-1,1);field.GetComponent<Image>().raycastTarget=true;
            var input=field.gameObject.AddComponent<InputField>();var label=Type(field,value,24,text);Stretch(label.rectTransform,12,4,12,4);label.supportRichText=false;
            input.textComponent=label;input.targetGraphic=field.GetComponent<Image>();input.characterLimit=limit;input.text=value;
            input.onValueChanged.AddListener(v=>changed(v));
        }
        void CreateCanvas()
        {
            solid=Texture(false);gradient=Texture(true);
            var o=new GameObject("League Manager · Native UI",typeof(RectTransform),typeof(Canvas),typeof(CanvasScaler),typeof(GraphicRaycaster));o.transform.SetParent(transform,false);
            canvas=o.GetComponent<Canvas>();canvas.renderMode=RenderMode.ScreenSpaceOverlay;
            var scale=o.GetComponent<CanvasScaler>();scale.uiScaleMode=CanvasScaler.ScaleMode.ScaleWithScreenSize;scale.referenceResolution=new Vector2(1600,900);scale.matchWidthOrHeight=.45f;
            safe=Node(o.transform,"Safe area");ApplySafe();
            if(!EventSystem.current){var ev=new GameObject("Touch navigation",typeof(EventSystem),typeof(StandaloneInputModule));ev.transform.SetParent(transform,false);}
        }
        void CreateLobby()
        {
            // Animated in-engine architectural backdrop. It is not a baked screenshot.
            var cam=new GameObject("Club atrium camera");cam.transform.SetParent(transform,false);lobby=cam.AddComponent<Camera>();lobby.clearFlags=CameraClearFlags.SolidColor;lobby.backgroundColor=bg;
            lobby.transform.position=new Vector3(0,3.8f,-12);lobby.transform.rotation=Quaternion.Euler(12,0,0);lobby.fieldOfView=51;
            lobbyRig=new GameObject("Club atrium");lobbyRig.transform.SetParent(transform,false);lobbyRig.AddComponent<NativeAtrium>().Build();
        }
        void Clear(Transform p){for(int i=p.childCount-1;i>=0;i--){var o=p.GetChild(i).gameObject;o.SetActive(false);Destroy(o);}}
        void Show(string next,bool reset=true)
        {
            page=next;if(reset){profileId=-1;search="";roleFilter=-1;sortMode=0;}
            Clear(safe);
            var wash=Box(safe,"Backdrop wash",new Color(.026f,.044f,.078f,.83f),true);Stretch(wash);
            bool menu=page=="Saves"||page=="Club selection"||page=="Create club";
            nav=Box(safe,"Navigation",new Color(.026f,.048f,.079f,.97f));nav.anchorMin=new Vector2(0,0);nav.anchorMax=new Vector2(0,1);nav.offsetMin=new Vector2(0,0);nav.offsetMax=new Vector2(222,0);
            var n=Column(nav,9,13);
            Caption(nav,"L E A G U E",29,gold,46);Caption(nav,"M A N A G E R",24,text,35);Caption(nav,"UNITY EDITION",15,cyan,24);Rule(nav);
            if(!menu&&career.Data!=null)
            {
                foreach(string p in pages){string item=p;Key(nav,item,()=>Show(item),-1,49,item==page);}
                Gap(nav,4);Key(nav,"Career slots",()=>Show("Saves"),-1,48);
            }
            else{Caption(nav,"FRANCHISE",19,muted,36);Key(nav,"Career slots",()=>Show("Saves"),-1,55,page=="Saves");Caption(nav,"Season 3 champion pool\n60 clubs · 6 regions",20,muted,82);}
            header=Box(safe,"Top bar",new Color(.037f,.063f,.101f,.98f));header.anchorMin=new Vector2(0,1);header.anchorMax=Vector2.one;header.offsetMin=new Vector2(222,-89);header.offsetMax=Vector2.zero;
            var hr=Row(header,15,16);Label(header,page.ToUpperInvariant(),-1,36,text,1);
            if(!menu&&career.Data!=null){Label(header,career.Club.tag+"  /  "+career.Data.year,220,25,cyan);Label(header,"$"+career.Data.cash.ToString("N0"),225,27,gold);}
            else Label(header,"SEASON 3  /  FRANCHISE",380,24,cyan);
            body=Node(safe,"Content frame");Stretch(body,238,14,16,105);
            sectionFade=body.gameObject.AddComponent<CanvasGroup>();sectionFade.alpha=0;reveal=0;
            var viewport=Box(body,"Viewport",new Color(0,0,0,0));Stretch(viewport);viewport.GetComponent<Image>().raycastTarget=true;viewport.gameObject.AddComponent<RectMask2D>();
            scroll=body.gameObject.AddComponent<ScrollRect>();scroll.viewport=viewport;scroll.horizontal=false;scroll.vertical=true;scroll.movementType=ScrollRect.MovementType.Clamped;scroll.scrollSensitivity=33;scroll.inertia=true;scroll.decelerationRate=.15f;
            content=Node(viewport,"Scroll content");content.anchorMin=new Vector2(0,1);content.anchorMax=new Vector2(1,1);content.pivot=new Vector2(.5f,1);content.anchoredPosition=Vector2.zero;content.sizeDelta=Vector2.zero;
            Column(content,12,2);var fit=content.gameObject.AddComponent<ContentSizeFitter>();fit.verticalFit=ContentSizeFitter.FitMode.PreferredSize;scroll.content=content;
            if(!string.IsNullOrEmpty(message)){var notice=Line(content,55,new Color(.12f,.18f,.24f));Label(notice,message,-1,22,gold,1);}
            switch(page)
            {
                case "Saves":Saves();break;case "Club selection":Clubs();break;case "Create club":CreateClub();break;
                case "Overview":Overview();break;case "Squad":Squad();break;case "Free agents":Market(false);break;case "Academy":Market(true);break;
                case "Training":Training();break;case "Tactics":Tactics();break;case "Staff":Staff();break;case "Standings":Standings();break;
                case "History":History();break;case "Player profile":Profile();break;case "Draft":Draft();break;
            }
        }
        void Heading(string title,string subtitle)
        {Caption(content,title,38,text,52);Caption(content,subtitle,22,muted,39);}
        void Saves()
        {
            Heading("Your career","Five independent save slots · Native Unity edition");
            for(int i=1;i<=5;i++)
            {
                int s=i;var d=career.Read(s);var row=Line(content,94);Label(row,"0"+s,76,37,gold);
                if(d==null){Label(row,"Empty career slot",-1,27,muted,1);Key(row,"New career",()=>{slot=s;Show("Club selection");},215);if(career.Data!=null)Key(row,"Copy here",()=>{career.Copy(s);Show("Overview");},175);}
                else{var c=d.teams[d.club];Label(row,c.name+"\n"+c.region+"  ·  "+d.year+" / W"+(d.week+1),-1,24,text,1);Label(row,c.wins+" W  /  "+c.losses+" L",200,25,cyan);Key(row,"Continue",()=>{if(career.Load(s))Show("Overview");},180,true);}
            }
            Field(content,"Import path",importPath,v=>importPath=v);
            var ir=Line(content,64);Label(ir,"Import a Unity-native export into an empty slot",-1,20,muted,1);
            for(int i=1;i<=5;i++){int s=i;Key(ir,""+s,()=>{if(!career.ImportNative(importPath,s))throw new InvalidOperationException("Import needs a valid native export and an empty slot");Show("Overview");},65,46,false,!career.Exists(s));}
            if(career.Data!=null){var er=Line(content,66);Label(er,"Current career: "+career.Club.name,-1,22,muted,1);Key(er,"Export JSON",()=>{career.Export();message=career.ExportPath;Show("Saves",false);},240);}
            Caption(content,"Old hybrid careers are not overwritten. This edition uses a separate native save format.",20,muted,45);
        }
        void Clubs()
        {
            Heading("Choose your franchise","Original club database · All six regions");
            var r=Line(content,61);Key(r,"Create your own club",()=>Show("Create club"),280,48,true);foreach(string x in NativeCareer.Regions){string a=x;Key(r,a,()=>{region=a;Show("Club selection",false);},105,48,region==a);}Key(r,"All",()=>{region="All";Show("Club selection",false);},80,48,region=="All");
            for(int i=0;i<career.Seed.rows.Length;i++)
            {int index=i;var t=career.Seed.rows[i];if(region!="All"&&t.region!=region)continue;var row=Line(content,88);Label(row,t.tag,120,33,cyan);Label(row,t.name+"\n"+string.Join("  ·  ",t.roster),-1,25,text,1);Label(row,t.region,100,23,muted);Label(row,t.@base.ToString(),72,30,gold);Key(row,"Select",()=>{career.Fresh(slot,index);Show("Overview");},155);}
        }
        void CreateClub()
        {
            Heading("Build a club from zero","Five empty starting positions. Recruit your team and staff.");
            Field(content,"Club name",customName,v=>customName=v,28);Field(content,"Club tag",customTag,v=>customTag=v.ToUpperInvariant(),4);
            var r=Line(content,65);foreach(string x in NativeCareer.Regions){string a=x;Key(r,a,()=>{customRegion=a;Show("Create club",false);},-1,48,customRegion==a);}
            Key(content,"Found club",()=>{career.Fresh(slot,career.Seed.rows.Length,customName.Trim(),customTag.Trim(),customRegion);Show("Overview");},-1,70,true);
        }
        void Overview()
        {
            var d=career.Data;var club=career.Club;int opp=career.Opponent;
            Heading(club.name,club.region+"  /  "+d.stage+"  /  Week "+(d.week+1));
            var stats=Line(content,107,new Color(.09f,.15f,.23f),18);
            Label(stats,club.wins+" W  /  "+club.losses+" L",-1,39,cyan,1);Label(stats,"Cash\n$"+d.cash.ToString("N0"),-1,28,gold,1);Label(stats,"Squad\n"+career.Contracted.Count()+" / 10",-1,28,text,1);
            var fixture=Line(content,140,panel,18);Label(fixture,"NEXT FIXTURE\n"+(opp>=0?club.tag+"  vs  "+d.teams[opp].tag:d.stage=="Offseason"?"Season complete":"Bye week"),-1,31,text,1);
            if(d.stage=="Offseason")Key(fixture,"Start next season",()=>{career.NextSeason();Show("Overview");},250,64,true);
            else if(opp<0)Key(fixture,"Advance week",()=>{career.Advance();Show("Overview");},240,64,true,career.Ready);
            else
            {
                Key(fixture,"Draft",()=>Show("Draft"),155,64,false,career.Ready&&string.IsNullOrEmpty(d.pending));
                Key(fixture,string.IsNullOrEmpty(d.pending)?"Watch 3D":"Resume 3D",Watch,205,64,true,career.Ready);
                Key(fixture,"Instant",()=>{career.Advance();Show("Overview");},155,64,false,career.Ready);
            }
            Caption(content,"STARTING FIVE",24,gold,35);
            for(int r=0;r<5;r++)if(club.roster[r]>=0)PlayerRow(club.roster[r],"Starter");else{var line=Line(content,66);Label(line,NativeCareer.Roles[r],90,24,cyan);Label(line,"Vacant position",-1,24,muted,1);Key(line,"Recruit",()=>Show("Free agents"),190);}
            Caption(content,"DEVELOPMENT REPORT",24,gold,35);Caption(content,d.lastTraining.Count==0?"No new improvements recorded.":string.Join("\n",d.lastTraining),23,muted,Mathf.Max(40,30*d.lastTraining.Count+10));
        }
        void OpenProfile(int id){profileId=id;Show("Player profile",false);}
        void PlayerRow(int id,string status)
        {
            var p=career.Data.players[id];var r=Line(content,91,panel);
            Label(r,NativeCareer.Roles[p.role],80,23,cyan);Label(r,p.name+"\n"+p.Report,-1,24,text,1);Label(r,p.Overall.ToString(),78,36,gold);Label(r,p.age+" yrs\n"+p.champion,152,22,muted);Label(r,status,116,22,muted);
            Key(r,"Profile",()=>OpenProfile(id),130,55);
            if(status=="Free agent"||status=="Prospect")Key(r,"Sign",()=>{career.Sign(id);message=p.name+" signed";Show(page,false);},125,55,true);
            else if(status=="Reserve")Key(r,"Promote",()=>{career.Promote(id);Show(page,false);},140,55,true);
        }
        void Squad(){Heading("Squad","Starting five · Five reserves · Contract and individual attributes");foreach(int i in career.Club.roster.Where(x=>x>=0))PlayerRow(i,"Starter");foreach(int i in career.Club.bench)PlayerRow(i,"Reserve");}
        void Market(bool academy)
        {
            Heading(academy?"Academy and scouting":"Free-agent market",academy?"Eight seasonal prospects · Imperfect scouting projections":"Recruit by role, current ability and contract cost");
            var row=Line(content,62);Key(row,"All",()=>{roleFilter=-1;Show(page,false);},90,48,roleFilter<0);
            for(int r=0;r<5;r++){int role=r;Key(row,NativeCareer.Roles[r],()=>{roleFilter=role;Show(page,false);},100,48,roleFilter==r);}
            Key(row,sortMode==0?"OVR ↓":sortMode==1?"Age ↑":"Fee ↑",()=>{sortMode=(sortMode+1)%3;Show(page,false);},150,48);
            if(academy)Key(row,"Reroll intake",()=>{career.Reroll();Show(page,false);},200,48,false,!career.Data.rerolled);
            var ids=(academy?career.Data.youth:career.Data.market).Where(i=>roleFilter<0||career.Data.players[i].role==roleFilter);
            ids=sortMode==0?ids.OrderByDescending(i=>career.Data.players[i].Overall):sortMode==1?ids.OrderBy(i=>career.Data.players[i].age):ids.OrderBy(i=>career.SigningFee(career.Data.players[i]));
            foreach(int i in ids)PlayerRow(i,academy?"Prospect":"Free agent");
            if(academy){Caption(content,"SCOUTING REPORTS  "+Math.Max(0,career.Benefit(3)-career.Data.scouted),22,gold,40);var s=Line(content,65);for(int r=0;r<5;r++){int role=r;Key(s,"Scout "+NativeCareer.Roles[r],()=>{career.Scout(role);Show(page,false);},-1,49);}}
        }
        void Profile()
        {
            if(profileId<0){Show("Squad");return;}var p=career.Data.players[profileId];int id=p.id;
            Heading(p.name,NativeCareer.Roles[p.role]+"  ·  "+p.age+" years  ·  "+p.champion+"  ·  "+p.Report);
            var top=Line(content,102);Label(top,p.Overall.ToString(),95,48,gold);Label(top,NativeCareer.Trainers[p.trainer],-1,28,cyan,1);Label(top,"$"+p.salary.ToString("N0")+" / year\n"+p.years+" years remaining",320,25,text);
            if(p.team==career.Data.club){Key(top,"Renew",()=>{career.Renew(id);Show("Player profile",false);},130);if(career.Club.bench.Contains(id))Key(top,"Release",()=>{career.Release(id);Show("Squad");},130);}
            string newName=p.name;Field(content,"Nickname",p.name,v=>newName=v,16);Key(content,"Rename player",()=>{career.Rename(id,newName);Show("Player profile",false);},-1,48);
            Caption(content,"ATTRIBUTE PROFILE",22,gold,35);
            for(int i=0;i<14;i++){var r=Line(content,51);Label(r,career.Seed.roles[p.role].names[i],265,23,muted);var track=Box(r,"Attribute bar",new Color(.12f,.23f,.31f));Layout(track,15,-1,1);var bar=Box(track,"Value",p.ratings[i]>=85?gold:cyan);bar.anchorMin=Vector2.zero;bar.anchorMax=new Vector2(p.ratings[i]/100f,1);bar.offsetMin=bar.offsetMax=Vector2.zero;Label(r,p.ratings[i].ToString(),75,25,text);}
            Caption(content,"CAREER STATISTICS",22,gold,35);Caption(content,p.games+" games  ·  "+p.kills+"/"+p.deaths+"/"+p.assists+" KDA  ·  "+p.cs+" CS  ·  "+p.wards+" wards  ·  "+p.damage.ToString("N0")+" damage",25,text,60);
            if(career.Data.market.Contains(id)||career.Data.youth.Contains(id))Key(content,"Sign · $"+career.SigningFee(p).ToString("N0"),()=>{career.Sign(id);Show("Squad");},-1,64,true);
        }
        void Training()
        {
            Heading("Development centre","Automatic weekly training, with optional individual focus");Key(content,"Set everyone to Auto",()=>{career.AutoAll();Show(page,false);},-1,54,true);
            foreach(int id in career.Contracted)
            {
                var p=career.Data.players[id];int current=career.Focus(p);var row=Line(content,89);Label(row,p.name+"\n"+NativeCareer.Trainers[p.trainer],-1,24,text,1);
                Label(row,current<0?"Ceiling reached":(p.focus<0?"AUTO · ":"")+career.Seed.roles[p.role].names[current],280,23,cyan);
                Key(row,"Change focus",()=>FocusPicker(id),190);Key(row,"Profile",()=>OpenProfile(id),125);
            }
        }
        void FocusPicker(int id)
        {
            var p=career.Data.players[id];Clear(content);Heading(p.name,"Choose the attribute to develop");Key(content,"Auto",()=>{career.SetFocus(id,-1);Show("Training",false);},-1,58,true);
            for(int i=0;i<14;i++){int k=i;Key(content,career.Seed.roles[p.role].names[k]+"  ·  "+p.ratings[k],()=>{career.SetFocus(id,k);Show("Training",false);},-1,57,p.focus==k);}
        }
        void Tactics()
        {
            Heading("Tactical command","Set a default strategy or a specific plan for the upcoming opponent");
            for(int i=0;i<NativeCareer.Plans.Length;i++){int p=i;var r=Line(content,70);Label(r,NativeCareer.Plans[i],-1,26,text,1);Key(r,"Default",()=>{career.SetPlan(p,false);Show(page,false);},185,48,career.Data.plan==i);Key(r,"For opponent",()=>{career.SetPlan(p,true);Show(page,false);},220,48,career.ActivePlan==i,career.Opponent>=0);}
            Caption(content,career.StaffLevel(2)>0&&career.Opponent>=0?"Analyst report: opponent favours "+NativeCareer.Plans[career.EnemyPlan]:"Hire an analyst to reveal the opponent's game plan.",24,cyan,52);
            Key(content,"Open draft room",()=>Show("Draft"),-1,64,true,career.Ready&&career.Opponent>=0&&string.IsNullOrEmpty(career.Data.pending));
        }
        void Staff()
        {
            Heading("Club operations","Eight staff departments with three contract tiers and distinct effects.");
            for(int i=0;i<8;i++){int role=i;var member=career.Data.staff.FirstOrDefault(x=>x.role==role);var r=Line(content,82);Label(r,NativeCareer.StaffRoles[i]+"\n"+NativeCareer.StaffAbout[i],-1,24,text,1);Label(r,member==null?"Vacant":member.name+"\n"+NativeCareer.StaffTiers[member.rank],240,23,cyan);Key(r,"Offers",()=>{staffRole=role;StaffOffers();},145);if(member!=null)Key(r,"Dismiss",()=>{career.Dismiss(role);Show(page,false);},145);}
        }
        void StaffOffers()
        {
            Clear(content);Heading(NativeCareer.StaffRoles[staffRole],NativeCareer.StaffAbout[staffRole]);
            for(int i=0;i<3;i++){int rank=i;var o=career.Offer(staffRole,rank);var r=Line(content,90);Label(r,NativeCareer.StaffTiers[rank]+"\n"+o.name,-1,26,text,1);Label(r,"$"+o.fee.ToString("N0")+" fee\n$"+o.wage.ToString("N0")+" / week",300,24,gold);Key(r,"Hire",()=>{career.Hire(staffRole,rank);Show("Staff",false);},150,54,true);}
        }
        void Standings()
        {
            Heading("Competition standings",career.Data.year+"  /  "+career.Data.stage);
            var row=Line(content,62);Key(row,"All",()=>{region="All";Show(page,false);},100,48,region=="All");foreach(string rr in NativeCareer.Regions){string r=rr;Key(row,r,()=>{region=r;Show(page,false);},115,48,region==r);}
            int place=0;foreach(int i in career.Standings(region)){var t=career.Data.teams[i];var r=Line(content,57,i==career.Data.club?raised:panel);Label(r,(++place).ToString(),60,23,muted);Label(r,t.tag,100,24,cyan);Label(r,t.name,-1,24,text,1);Label(r,t.region,110,22,muted);Label(r,t.wins+"–"+t.losses,130,24,text);Label(r,(100*t.Rate).ToString("0")+"%",100,24,gold);}
            if(career.Data.stage=="World playoffs"){Caption(content,"WORLD PLAYOFF BRACKET",25,gold,40);foreach(var g in career.Data.playoff)Caption(content,career.Data.teams[g.a].name+"  vs  "+career.Data.teams[g.b].name,26,text,46);}
        }
        void History()
        {
            Heading("Match archive","Career results and individual match box scores");
            foreach(var ch in career.Data.champions.AsEnumerable().Reverse())Caption(content,ch.year+" WORLD CHAMPION  ·  "+career.Data.teams[ch.team].name,25,gold,43);
            foreach(var m in career.Data.history.Where(x=>x.a==career.Data.club||x.b==career.Data.club).Take(120))
            {var r=Line(content,73);Label(r,m.year+" / W"+(m.week+1),145,21,muted);Label(r,career.Data.teams[m.a].tag+"  "+m.kills[0]+" : "+m.kills[1]+"  "+career.Data.teams[m.b].tag,-1,27,text,1);Label(r,m.winner==career.Data.club?"VICTORY":"DEFEAT",145,24,m.winner==career.Data.club?green:red);Key(r,"Box score",()=>BoxScore(m),170);}
        }
        void BoxScore(NativeHistory m)
        {
            Clear(content);Heading(career.Data.teams[m.a].name+" vs "+career.Data.teams[m.b].name,m.minutes+" minutes · "+m.stage);
            foreach(var p in m.players){var r=Line(content,63);Label(r,NativeCareer.Roles[p.role],80,22,cyan);Label(r,p.name+"  /  "+p.champion,-1,24,text,1);Label(r,p.kills+"/"+p.deaths+"/"+p.assists,115,25,gold);Label(r,p.cs+" CS",105,22,muted);Label(r,p.damage+" DMG",145,22,muted);Label(r,p.wards+" W",90,22,muted);}
        }
        void Draft()
        {
            var draft=career.Draft();Heading("Draft chamber",career.Club.name+"  vs  "+career.Data.teams[career.Opponent].name);
            var h=Line(content,65);Label(h,draft.Complete?"Draft locked":(draft.Side==0?"YOUR TURN":"OPPONENT TURN")+" · "+(draft.Ban?"BAN":"PICK")+"  "+(draft.Moves.Count+1)+"/20",-1,27,cyan,1);
            if(!draft.Complete){Key(h,"Auto next",()=>{draft.Auto();Show("Draft",false);},165);Key(h,"Auto finish",()=>{draft.Finish();career.Data.draft=new List<NativeDraftMove>(draft.Moves);career.Save();Show("Draft",false);},175,true);}
            Key(h,"Reset",()=>{career.ResetDraft();Show("Draft",false);},115);
            for(int role=0;role<5;role++){var row=Line(content,56);Label(row,draft.Picks[0][role]??"—",-1,24,cyan,1);Label(row,NativeCareer.Roles[role],100,22,muted);Label(row,draft.Picks[1][role]??"—",-1,24,red,1);}
            Caption(content,"BANS   "+string.Join(" · ",draft.Moves.Where(m=>m.ban).Select(m=>m.champion)),21,muted,64);
            if(draft.Complete){Key(content,"Watch match in 3D",Watch,-1,69,true);Key(content,"Instant result",()=>{career.Advance();Show("Overview");},-1,56);return;}
            var tabs=Line(content,60);for(int i=0;i<5;i++){int role=i;Key(tabs,NativeCareer.Roles[i],()=>{draftRole=role;Show("Draft",false);},-1,48,draftRole==i);}
            var options=draft.Options(draftRole).OrderBy(x=>x.name).ToArray();
            if(draft.Side!=0)Caption(content,"Opponent to act. Tap Auto next to continue.",24,muted,48);
            foreach(var x in options){var row=Line(content,55);Label(row,x.name,-1,25,text,1);Label(row,styles[x.style],220,23,muted);Key(row,draft.Ban?"Ban":"Lock",()=>{if(draft.Side==0&&draft.Lock(x.role,x.name))Show("Draft",false);},140,43,true,draft.Side==0);}
        }
        void Watch()
        {
            string packet=career.Prepare();canvas.gameObject.SetActive(false);lobby.gameObject.SetActive(false);lobbyRig.SetActive(false);watching=true;
            var o=new GameObject("Native match director");o.transform.SetParent(transform,false);viewer=o.AddComponent<MatchViewer>();
            viewer.Closed+=CompleteMatch;viewer.Abandoned+=LeaveMatch;viewer.LoadMatch(packet);
        }
        void LeaveMatch(){if(!watching)return;watching=false;viewer.gameObject.SetActive(false);Destroy(viewer.gameObject);viewer=null;lobby.gameObject.SetActive(true);lobbyRig.SetActive(true);canvas.gameObject.SetActive(true);Show("Overview");}
        void CompleteMatch(){if(!watching)return;try{career.Advance();}catch(Exception e){message=e.Message;Debug.LogException(e);}LeaveMatch();}
    }
}

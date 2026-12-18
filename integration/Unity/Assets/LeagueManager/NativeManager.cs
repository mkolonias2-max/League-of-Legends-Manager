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
        readonly string[] groups={"Matchday","Roster","Club","League"};
        readonly string[] staffTerms={"Low cost","Standard","Higher budget"};
        readonly string[][] groupPages={
            new[]{"Overview","Tactics","Draft"},
            new[]{"Squad","Training","Free agents","Transfers","Academy"},
            new[]{"Staff"},
            new[]{"Standings","History"}
        };
        readonly Dictionary<string,string> pageCaptions=new Dictionary<string,string>{
            {"Overview","Fixture desk"},{"Tactics","Game plan"},{"Draft","Draft room"},
            {"Squad","Players"},{"Training","Development"},{"Free agents","Free agents"},{"Transfers","Transfers"},{"Academy","Academy"},
            {"Staff","Staff & operations"},{"Standings","Table"},{"History","Match archive"}};
        readonly string[] planPitch={
            "A safe baseline when there is no clear matchup to exploit.",
            "Force lane plays and make your early lead count before the opponent scales.",
            "Trade early pressure for stronger late-game fights.",
            "Play around river and neutral objectives instead of chasing kills.",
            "Stretch the map through side lanes instead of committing five to every fight.",
            "Keep your carry alive and lean into grouped fights.",
            "Invest in mid priority and use it to create opportunities elsewhere."
        };
        readonly string[] styles={"Vanguard","Fighter","Duelist","Assassin","Control","Poke","Carry","Enchanter"};
        string page="Saves",message="",region="All",profileBack="Squad";
        int slot=1,roleFilter=-1,staffRole=0,draftRole=0,sortMode=0,profileId=-1,section,staffSection,staffTier;
        string customName="",customTag="",customRegion="LCK",importPath="";
        MatchViewer viewer;bool watching,includeUnwilling;
        Rect lastSafe;
        float reveal=1;
        CanvasGroup sectionFade;
        readonly List<UnityEngine.Object> owned=new List<UnityEngine.Object>();
        void Start()
        {
            Application.targetFrameRate=60;Screen.sleepTimeout=SleepTimeout.NeverSleep;
            QualitySettings.antiAliasing=4;
            font=Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if(!font)font=Resources.Load<Font>("LeagueType");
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
                else if(page=="Player profile")Show(profileBack,false);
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
            var r=Node(p,"Text");var t=r.gameObject.AddComponent<Text>();t.font=font;t.text=value;t.fontSize=size;t.color=color;t.alignment=anchor;t.supportRichText=false;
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
            var label=Type(r,value,24,accent?gold:active?text:muted,TextAnchor.MiddleCenter);
            label.fontStyle=accent?FontStyle.Bold:FontStyle.Normal;label.resizeTextForBestFit=true;label.resizeTextMinSize=20;label.resizeTextMaxSize=24;Stretch(label.rectTransform,8,4,8,4);
            var ar=Box(r,"Pressed state edge",accent?gold:new Color(.24f,.40f,.54f,.85f));
            ar.anchorMin=Vector2.zero;ar.anchorMax=new Vector2(1,0);ar.offsetMin=Vector2.zero;ar.offsetMax=new Vector2(0,accent?4:2);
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
            var scale=o.GetComponent<CanvasScaler>();scale.uiScaleMode=CanvasScaler.ScaleMode.ScaleWithScreenSize;scale.referenceResolution=new Vector2(1440,810);scale.matchWidthOrHeight=0;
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
        static void Top(RectTransform r,float y,float height)
        {
            r.anchorMin=new Vector2(0,1);r.anchorMax=new Vector2(1,1);
            r.offsetMin=new Vector2(0,-y-height);r.offsetMax=new Vector2(0,-y);
        }
        void Show(string next,bool reset=true)
        {
            page=next;if(reset){profileId=-1;roleFilter=-1;sortMode=0;}
            for(int i=0;i<groupPages.Length;i++)if(groupPages[i].Contains(page))section=i;
            Clear(safe);
            var wash=Box(safe,"Backdrop wash",new Color(.024f,.037f,.065f,.91f),true);Stretch(wash);
            bool menu=page=="Saves"||page=="Club selection"||page=="Create club"||career.Data==null;
            header=Box(safe,"League Manager header",new Color(.039f,.069f,.112f));
            Top(header,0,72);Row(header,10,9);
            var brand=Type(header,"LEAGUE  /  MANAGER",24,gold);brand.fontStyle=FontStyle.Bold;Layout(brand.rectTransform,48,246);
            if(!menu)
            {
                for(int i=0;i<groups.Length;i++){int g=i;Key(header,groups[i],()=>Show(groupPages[g][0]),-1,54,g==section);}
                Label(header,career.Club.tag+"  ·  "+career.Data.year,154,22,cyan);
                Key(header,"Saves",()=>Show("Saves"),97,54);
            }
            else
            {
                Label(header,"SEASON 3  /  FRANCHISE", -1,23,muted,1);
                if(page!="Saves")Key(header,"Career slots",()=>Show("Saves"),172,54);
            }
            if(!menu)
            {
                nav=Box(safe,"Section navigation",new Color(.052f,.085f,.133f));
                Top(nav,72,61);Row(nav,8,4);
                foreach(string p in groupPages[section])
                {
                    string item=p;
                    bool available=item!="Draft"||(career.Ready&&career.Opponent>=0&&string.IsNullOrEmpty(career.Data.pending));
                    Key(nav,pageCaptions[item],()=>Show(item),169,52,item==page,available);
                }
                if(page=="Player profile")Key(nav,"Back to list",()=>Show(profileBack),154,52);
                Label(nav,"", -1,22,muted,1);
                Label(nav,career.Data.stage.ToUpperInvariant()+"  /  W"+(career.Data.week+1),272,21,muted);
            }
            body=Node(safe,"Content frame");Stretch(body,14,10,14,menu?86:146);
            sectionFade=body.gameObject.AddComponent<CanvasGroup>();sectionFade.alpha=0;reveal=0;
            var viewport=Box(body,"Viewport",new Color(0,0,0,0));Stretch(viewport);viewport.GetComponent<Image>().raycastTarget=true;viewport.gameObject.AddComponent<RectMask2D>();
            scroll=body.gameObject.AddComponent<ScrollRect>();scroll.viewport=viewport;scroll.horizontal=false;scroll.vertical=true;scroll.movementType=ScrollRect.MovementType.Clamped;scroll.scrollSensitivity=33;scroll.inertia=true;scroll.decelerationRate=.15f;
            content=Node(viewport,"Scroll content");content.anchorMin=new Vector2(0,1);content.anchorMax=new Vector2(1,1);content.pivot=new Vector2(.5f,1);content.anchoredPosition=Vector2.zero;content.sizeDelta=Vector2.zero;
            Column(content,12,2);var fit=content.gameObject.AddComponent<ContentSizeFitter>();fit.verticalFit=ContentSizeFitter.FitMode.PreferredSize;scroll.content=content;
            if(!string.IsNullOrEmpty(message)){var notice=Line(content,70,new Color(.12f,.18f,.24f));Label(notice,message,-1,22,gold,1);}
            switch(page)
            {
                case "Saves":Saves();break;case "Club selection":Clubs();break;case "Create club":CreateClub();break;
                case "Overview":Overview();break;case "Squad":Squad();break;case "Free agents":Market(false);break;case "Academy":Market(true);break;case "Transfers":Market(false,true);break;
                case "Training":Training();break;case "Tactics":Tactics();break;case "Staff":Staff();break;case "Standings":Standings();break;
                case "History":History();break;case "Player profile":Profile();break;case "Draft":Draft();break;
            }
            if(page=="Overview"&&career.NewYouthNotice)YouthNotice();
            else if(page=="Overview"&&career.NewAcademyBids)AcademyBidNotice();
        }
        void AcademyBidNotice()
        {
            var pending=career.AcademyBids().Where(x=>!x.seen).Take(3).ToArray();
            if(pending.Length==0)return;
            var veil=Box(safe,"Academy market overlay",new Color(.01f,.019f,.035f,.86f));Stretch(veil);
            veil.GetComponent<Image>().raycastTarget=true;
            var card=Box(veil,"Academy bids",new Color(.067f,.112f,.184f));
            card.anchorMin=card.anchorMax=new Vector2(.5f,.5f);card.sizeDelta=new Vector2(740,225+pending.Length*63);
            Column(card,8,23);
            Caption(card,"ACADEMY TRANSFER INTEREST",33,gold,48);
            Caption(card,"Other clubs have made offers for your prospects.",24,muted,41);
            foreach(var q in pending)
            {
                var row=Line(card,55,raised);
                Label(row,career.Data.players[q.player].name,-1,25,text,1);
                Label(row,career.Data.teams[q.buyer].tag+"  ·  $"+q.fee.ToString("N0"),270,23,cyan);
            }
            var actions=Line(card,66,new Color(0,0,0,0),0);
            Key(actions,"Later",()=>{career.SeeAcademyBids();veil.gameObject.SetActive(false);Destroy(veil.gameObject);},-1,58);
            Key(actions,"Review in academy",()=>{career.SeeAcademyBids();Show("Academy");},-1,58,true);
        }
        void YouthNotice()
        {
            var veil=Box(safe,"New academy prospects overlay",new Color(.01f,.019f,.035f,.86f));Stretch(veil);
            veil.GetComponent<Image>().raycastTarget=true;
            var ids=career.Data.latestYouth.Where(career.Data.youth.Contains).ToArray();
            if(ids.Length==0){career.SeeYouthNotice();veil.gameObject.SetActive(false);Destroy(veil.gameObject);return;}
            var card=Box(veil,"Academy arrivals",new Color(.067f,.112f,.184f));
            card.anchorMin=card.anchorMax=new Vector2(.5f,.5f);card.sizeDelta=new Vector2(740,225+ids.Length*63);
            Column(card,8,23);
            Caption(card,ids.Length==1?"NEW ACADEMY PROSPECT":"NEW ACADEMY PROSPECTS",34,gold,48);
            Caption(card,"A new intake is available to scout and sign.",24,muted,41);
            foreach(int id in ids)
            {
                var prospect=career.Data.players[id];var row=Line(card,55,raised);
                Label(row,NativeCareer.Roles[prospect.role],92,23,cyan);
                Label(row,prospect.name,-1,25,text,1);
                Label(row,prospect.Report,330,21,muted,1);
            }
            var actions=Line(card,66,new Color(0,0,0,0),0);
            Key(actions,"Later",()=>{career.SeeYouthNotice();veil.gameObject.SetActive(false);Destroy(veil.gameObject);if(career.NewAcademyBids)AcademyBidNotice();},-1,58);
            Key(actions,"Open academy",()=>{career.SeeYouthNotice();Show("Academy");},-1,58,true);
        }
        void Heading(string title,string subtitle)
        {
            var h=Caption(content,title,38,text,49);h.fontStyle=FontStyle.Bold;
            Caption(content,subtitle,23,muted,44);
        }
        void Section(Transform p,string name)
        {
            var h=Caption(p,name,20,cyan,32);h.fontStyle=FontStyle.Bold;
        }
        RectTransform Card(RectTransform parent,string name,float flex=1)
        {
            var c=Box(parent,name,new Color(.080f,.126f,.190f),true);Layout(c,54,-1,flex);Column(c,7,14);return c;
        }
        void Metric(RectTransform parent,string title,string value,Color color)
        {
            var c=Card(parent,title);Section(c,title);
            var t=Caption(c,value,32,color,38);t.fontStyle=FontStyle.Bold;
        }
        void Saves()
        {
            Heading("Your career","Five independent save slots · Native Unity edition");
            for(int i=1;i<=5;i++)
            {
                int s=i;var d=career.Read(s);var row=Line(content,94);Label(row,"0"+s,76,37,gold);
                if(d==null){Label(row,"Empty career slot",-1,27,muted,1);Key(row,"New career",()=>{slot=s;Show("Club selection");},215);if(career.Data!=null)Key(row,"Copy here",()=>{career.Copy(s);Show("Overview");},175);}
                else{var c=d.teams[d.club];Label(row,c.name+"\n"+c.region+"  ·  "+d.year+" / W"+(d.week+1),-1,24,text,1);Label(row,c.wins+" W  /  "+c.losses+" L",168,25,cyan);Key(row,"Continue",()=>{if(career.Load(s))Show("Overview");},180,accent:true);}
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
            int academyOffers=career.AcademyBids().Count();
            if(academyOffers>0)
            {
                var interest=Line(content,57);
                Label(interest,academyOffers+" live offers for academy players",-1,23,cyan,1);
                Key(interest,"Review bids",()=>{career.SeeAcademyBids();Show("Academy");},181,46,true);
            }
            WeeklyClubEvent();
            if(d.clubRetirements!=null&&d.clubRetirements.Count>0)
            {
                Section(content,"YOUR CLUB  /  RETIREMENTS");
                foreach(string retirement in d.clubRetirements.Take(5))Caption(content,retirement,22,gold,37);
            }
            if(d.contractDepartures!=null&&d.contractDepartures.Count>0)
            {
                Section(content,"OFFSEASON  /  CONTRACT EXPIRIES");
                foreach(string departure in d.contractDepartures.Take(5))Caption(content,departure,22,muted,37);
            }
            if(d.stage=="Offseason")
            {
                var expiring=career.Contracted.Where(i=>d.players[i].years<=1).ToArray();
                if(expiring.Length>0)Section(content,"CONTRACTS EXPIRING BEFORE NEXT SEASON");
                foreach(int id in expiring)
                {
                    var r=Line(content,55);Label(r,d.players[id].name+" · "+NativeCareer.Roles[d.players[id].role],-1,22,text,1);
                    Key(r,"Review contract",()=>OpenProfile(id),191,47,true);
                }
            }
            var fixture=opp<0?null:d.teams[opp];
            var summary=Line(content,109,new Color(.042f,.073f,.116f),4);
            Metric(summary,"RECORD",club.wins+" W   "+club.losses+" L",cyan);
            Metric(summary,"BUDGET","$"+d.cash.ToString("N0"),gold);
            Metric(summary,"STARTERS",club.roster.Count(x=>x>=0)+" / 5",text);
            Metric(summary,"REPUTATION",career.Reputation.ToString(),text);
            Metric(summary,"RECENT FORM",RecentForm(),text);

            var finances=Line(content,75,new Color(.048f,.080f,.122f));
            Label(finances,"CLUB FINANCES",170,22,cyan,1);
            Label(finances,"Guaranteed $"+career.WeeklyBaseIncome.ToString("N0"),-1,22,text,1);
            Label(finances,"Payroll $"+career.WeeklyPayroll.ToString("N0"),-1,22,text,1);
            Label(finances,"Costs $"+career.WeeklyCosts.ToString("N0"),-1,22,muted,1);
            int net=d.financeIncome-d.financeCosts;
            Label(finances,"Last week "+(net>=0?"+$":"−$")+Math.Abs(net).ToString("N0"),-1,22,net<0?red:cyan,1);
            if(d.stage!="Offseason")
            {
                int forecast=career.ProjectedWeeklyNet;
                var budget=Line(content,49,new Color(.048f,.080f,.122f));
                string scenario=fixture!=null?"if you lose":"without a fixture";
                Label(budget,"Next week "+scenario+": "+(forecast>=0?"+$":"−$")+Math.Abs(forecast).ToString("N0"),-1,22,forecast<0?red:cyan,1);
                if(forecast<0)Label(budget,career.CashRunwayWeeks==0?"Under one week of cash":career.CashRunwayWeeks+" weeks of cash at this rate",-1,21,red,1);
                if(career.WeeklyExpansionSupport>0)Label(budget,"Includes $"+career.WeeklyExpansionSupport.ToString("N0")+" starter support",-1,21,muted,1);
            }
            if(career.ProvenClubReputation>0)
            {
                var earned=Line(content,49,new Color(.048f,.080f,.122f));
                Label(earned,"Club track record: +"+career.ProvenClubReputation+" reputation",-1,21,cyan,1);
                Label(earned,"Earned sponsorship: $"+career.WeeklyEarnedSponsorship.ToString("N0")+"/week",-1,21,text,1);
            }
            if(d.historicalSponsorSettlement>0)
            {
                var recovery=Line(content,47);
                Label(recovery,"Past-season sponsor settlement: +$"+d.historicalSponsorSettlement.ToString("N0")+" (one time)",-1,21,gold,1);
            }
            if(d.boardDebt>0||d.expansionTransitionGrant>0)
            {
                var debt=Line(content,47);
                if(d.boardDebt>0)Label(debt,"Board debt $"+d.boardDebt.ToString("N0")+" · repay only from surplus",-1,20,muted,1);
                if(d.expansionTransitionGrant>0)Label(debt,"Catch-up funding applied: +$"+d.expansionTransitionGrant.ToString("N0"),-1,20,cyan,1);
            }
            bool pending=!string.IsNullOrEmpty(d.pending);
            var hero=Box(content,"Matchday hero",new Color(.12f,.24f,.35f),true);
            Layout(hero,170);Column(hero,4,13);
            Section(hero,pending?"MATCH IN PROGRESS":"NEXT FIXTURE  /  "+club.region);
            string title=fixture!=null?club.tag+"  vs  "+fixture.tag:d.stage=="Offseason"?"Season complete":"Bye week";
            var matchup=Caption(hero,title,38,text,47);matchup.fontStyle=FontStyle.Bold;
            var actions=Node(hero,"Matchday actions");Layout(actions,57);Row(actions,8);
            if(d.stage=="Offseason")Key(actions,"Start next season",()=>{career.NextSeason();Show("Overview");},-1,56,true);
            else if(fixture==null)Key(actions,"Advance week",()=>{career.Advance();Show("Overview");},-1,56,true,career.Ready);
            else
            {
                Key(actions,pending?"Resume live match":"Watch live match",Watch,-1,56,true,career.Ready);
                Key(actions,"Draft room",()=>Show("Draft"),-1,56,false,career.Ready&&!pending);
                Key(actions,"Quick result",()=>{career.Advance();Show("Overview");},-1,56,false,career.Ready);
                Key(actions,"Game plan",()=>Show("Tactics"),-1,56,false,!career.Busy);
            }

            if(!career.Ready)
            {
                var need=Line(content,70);Label(need,"Fill your vacant starting positions to play your next fixture.",-1,24,text,1);
                Key(need,"Recruit starters",()=>Show("Free agents"),245,54,true);
            }
            if(fixture!=null)
            {
                if(career.Ready)Caption(content,"Watch live to make coaching calls at 8 and 19 minutes  ·  Quick result simulates without stopping.",22,muted,43);
                MatchupBrief(opp);
            }

            var lower=Line(content,169,new Color(.042f,.073f,.116f),4);
            var team=Card(lower,"Squad shortcut");Section(team,"ROSTER");
            Caption(team,career.Contracted.Count()+" under contract  /  "+club.bench.Count+" reserves",24,text,37);
            Key(team,"Manage squad",()=>Show("Squad"),-1,52);
            var growth=Card(lower,"Development shortcut");Section(growth,"WEEKLY DEVELOPMENT");
            Caption(growth,d.lastTraining.Count==0?"No improvements recorded yet":d.lastTraining.Count+" development updates",24,text,37);
            Key(growth,"Training report",()=>Show("Training"),-1,52);
        }
        string RecentForm()
        {
            var d=career.Data;
            var items=d.history.Where(x=>x.a==d.club||x.b==d.club).Take(5).Reverse().Select(x=>x.winner==d.club?"W":"L").ToArray();
            return items.Length==0?"No matches":string.Join("  ",items);
        }
        void MatchupBrief(int opp)
        {
            var d=career.Data;var our=career.Club;var them=d.teams[opp];
            var title=Line(content,68);Label(title,them.name,-1,27,text,1);
            Label(title,them.wins+" W / "+them.losses+" L",172,22,muted);
            Label(title,NativeCareer.Plans[career.ActivePlan],264,22,cyan);
            Key(title,"Scout & plan",()=>Show("Tactics"),188,52);
            var compare=Line(content,114,new Color(.042f,.073f,.116f),4);
            for(int r=0;r<5;r++)
            {
                int a=our.roster[r],b=them.roster[r];
                string strengths=(a>=0?d.players[a].Overall.ToString():"—")+"  /  "+(b>=0?d.players[b].Overall.ToString():"—");
                Color col=a<0||b<0?muted:d.players[a].Overall-d.players[b].Overall>=4?cyan:d.players[b].Overall-d.players[a].Overall>=4?red:text;
                Metric(compare,NativeCareer.Roles[r]+"  ·  OVR",strengths,col);
            }
        }
        void OpenProfile(int id){reviewAcademyPlayer=-1;saleConfirmId=-1;profileId=id;profileBack=page;Show("Player profile",false);}
        void WeeklyClubEvent()
        {
            var e=career.ClubEvent;
            if(e==null)return;
            var options=career.ClubEventOptions();
            var card=Box(content,"Club event",new Color(.095f,.150f,.218f),true);
            Layout(card,e.choice>=0?110:172);Column(card,4,12);
            Section(card,"THIS WEEK  /  "+career.ClubEventTitle());
            Caption(card,e.choice>=0?"Chose: "+career.ClubEventOptionText(options[e.choice]):career.ClubEventDetail(),22,text,48);
            if(e.choice>=0)return;
            var actions=Node(card,"Event choices");Layout(actions,55);Row(actions,8);
            for(int i=0;i<options.Length;i++)
            {
                int choice=i;var o=options[i];
                bool eligible=!career.Busy&&(o.cash>=0||career.Data.cash>=-o.cash)&&
                    (o.recovery==0||e.player>=0&&career.Data.players[e.player].team==career.Data.club);
                Key(actions,career.ClubEventOptionText(o),()=>{career.ResolveClubEvent(choice);Show("Overview",false);},-1,54,false,eligible);
            }
        }
        void PlayerRow(int id,string status)
        {
            var p=career.Data.players[id];var r=Line(content,91,panel);
            Label(r,NativeCareer.Roles[p.role],80,23,cyan);Label(r,p.name+"\n"+p.Report,-1,24,text,1);Label(r,p.Overall.ToString(),78,36,gold);Label(r,p.age+" yrs\n"+p.champion,166,22,muted);string condition=NativeCareer.ConditionText(p);Label(r,status=="Free agent"||status=="Prospect"?"$"+career.SigningFee(p).ToString("N0"):status+(condition.Length>0?"\n"+condition:""),175,21,condition.Length>0?gold:muted);
            Key(r,"Profile",()=>OpenProfile(id),130,55);
            if(status=="Free agent"||status=="Prospect")Key(r,"Sign",()=>{career.Sign(id);message=p.name+" signed";Show(page,false);},125,55,true);
            else if(status=="Reserve")Key(r,"Promote",()=>{career.Promote(id);Show(page,false);},140,55,true);
        }
        void Squad(){Heading("Squad","Starting five · Five reserves · Open a player profile to see transfer bids");foreach(int i in career.Club.roster.Where(x=>x>=0))PlayerRow(i,"Starter");foreach(int i in career.Club.bench)PlayerRow(i,"Reserve");}
        bool showTransferNews,showTransferListings;
        void ListedPlayers()
        {
            var listed=career.TransferListings.ToArray();
            Section(content,"YOUR TRANSFER LIST");
            if(listed.Length==0)Caption(content,"Transfer-list a player from their Squad profile. You decide whether to accept any bid.",22,muted,58);
            foreach(int id in listed)
            {
                var p=career.Data.players[id];var q=career.SaleOffer(id);
                var r=Line(content,75,panel);
                Label(r,p.name+" · "+NativeCareer.Roles[p.role],-1,24,text,1);
                Label(r,q.willing?q.source+" · $"+q.fee.ToString("N0"):"No suitable bid",250,22,q.willing?gold:muted);
                Key(r,"Review",()=>OpenProfile(id),147,50,true);
            }
        }
        void TransferNews()
        {
            if(career.Data.leagueRetirements!=null&&career.Data.leagueRetirements.Count>0)
            {
                Section(content,"LEAGUE  /  RETIREMENTS");
                foreach(string retirement in career.Data.leagueRetirements)Caption(content,retirement,22,muted,36);
            }
            Section(content,"RECENT CLUB DEALS");
            var deals=career.Data.clubDeals;
            if(deals==null||deals.Count==0)
            {
                Caption(content,"No deals yet. CPU clubs review their squads at regional transfer windows and between seasons.",23,muted,58);
                return;
            }
            foreach(var d in deals.Take(12))
            {
                var player=career.Data.players[d.player];
                var row=Line(content,81,panel);
                Label(row,d.year+" · W"+(d.week+1),125,22,muted);
                Label(row,player.name+" · "+NativeCareer.Roles[d.role]+"   /   "+career.Data.teams[d.seller].tag+" → "+career.Data.teams[d.buyer].tag+" "+(char)10+d.reason,-1,22,text,1);
                Label(row,"$"+d.fee.ToString("N0"),170,24,gold);
            }
        }
        void Market(bool academy,bool transfers=false)
        {
            Heading(academy?"Academy and scouting":transfers?"Transfer market":"Free-agent market",
                academy?"Develop your prospects or sell their rights to a club with a plan for them.":transfers?"Recruit contracted players from other clubs. Transfer fees and wages are separate.":"Recruit unattached players by role, current ability, and contract cost.");
            if(transfers)
            {
                var tabs=Line(content,56);
                Key(tabs,"Available targets",()=>{showTransferNews=false;showTransferListings=false;Show("Transfers",false);},200,46,!showTransferNews&&!showTransferListings);
                Key(tabs,"League deals",()=>{showTransferNews=true;showTransferListings=false;Show("Transfers",false);},175,46,showTransferNews);
                Key(tabs,"Your listings ("+career.TransferListings.Count()+")",()=>{showTransferListings=true;showTransferNews=false;Show("Transfers",false);},192,46,showTransferListings);
                if(showTransferListings){ListedPlayers();return;}
                if(showTransferNews){TransferNews();return;}
            }
            var row=Line(content,66);Key(row,"All roles",()=>{roleFilter=-1;Show(page,false);},112,50,roleFilter<0);
            for(int r=0;r<5;r++){int role=r;Key(row,NativeCareer.Roles[r],()=>{roleFilter=role;Show(page,false);},92,50,roleFilter==r);}
            Key(row,sortMode==0?"Overall ↓":sortMode==1?"Age ↑":"Fee ↑",()=>{sortMode=(sortMode+1)%3;Show(page,false);},152,50);
            if(!academy)
                Key(row,includeUnwilling?"Show: Everyone":"Show: Willing to join",()=>{includeUnwilling=!includeUnwilling;Show(page,false);},245,50,!includeUnwilling);
            else
                Key(row,"Reroll intake",()=>{career.Reroll();Show(page,false);},188,50,false,career.CanRerollYouth);
            if(academy)
            {
                int next=career.NextYouthWeek;
                var status=Line(content,72);
                Label(status,next>0?"Next youth arrivals  /  Week "+next:"No more scheduled youth arrivals this season",-1,24,cyan,1);
                int slots=NativeCareer.YouthIntakeCap-career.YouthIntakeUsed;
                int left=Math.Max(0,Math.Min(slots,career.Benefit(3)-career.Data.scouted));
                Label(status,career.YouthIntakeUsed+"/"+NativeCareer.YouthIntakeCap+" intake slots  ·  "+left+" scout reports",275,22,muted);
                for(int r=0;r<5;r++){int role=r;Key(status,NativeCareer.Roles[r],()=>{career.Scout(role);Show(page,false);},85,52,false,left>0&&!career.Busy);}
            }
            if(academy)
            {
                var bids=career.AcademyBids().ToArray();
                if(bids.Length>0)Caption(content,bids.Length+" academy rights bids. Open the prospect’s profile to review the offers.",23,cyan,49);
            }
            var ids=(transfers?career.TransferTargets(roleFilter):academy?(IEnumerable<int>)career.Data.youth:career.Data.market)
                .Where(i=>roleFilter<0||career.Data.players[i].role==roleFilter);
            var candidates=ids.Select(i=>new{id=i,quote=career.RecruitmentOffer(i)}).ToArray();
            var shown=candidates.Where(x=>academy||includeUnwilling||x.quote.willing);
            shown=sortMode==0?shown.OrderByDescending(x=>career.Data.players[x.id].Overall):sortMode==1?shown.OrderBy(x=>career.Data.players[x.id].age):shown.OrderBy(x=>x.quote.fee);
            int count=0;
            foreach(var x in shown)
            {
                ++count;
                RecruitmentRow(x.id,academy,transfers);
            }
            if(count==0)Caption(content,includeUnwilling||academy?"No players match this role filter.":"No willing players match this role filter. Try all roles or show everyone.",24,muted,66);
        }
        void RecruitmentRow(int id,bool academy,bool transfer)
        {
            var p=career.Data.players[id];var q=career.RecruitmentOffer(id);
            var premium=q.willing?q:career.RecruitmentOffer(id,true);
            bool arrived=academy&&career.Data.latestYouth!=null&&career.Data.latestYouth.Contains(id);
            var r=Line(content,102,arrived?raised:panel);
            Label(r,NativeCareer.Roles[p.role],72,22,cyan);
            Label(r,p.name+"  ·  "+p.age+" yrs\n"+(arrived?"NEW  /  ":"")+(academy?p.Report:q.source),-1,24,text,1);
            Label(r,p.Overall.ToString(),65,29,gold);
            Label(r,"Fee  $"+q.fee.ToString("N0")+"\n$"+(q.willing?q.wage:premium.willing?premium.wage:q.wage).ToString("N0")+" / year",180,20,muted);
            string blocked=!q.starting&&career.Club.bench.Count>=5?"Bench full":"Over budget";
            int bids=academy?career.AcademyBids(id).Count():0;
            string state=bids>0?bids+" rights bid"+(bids==1?"":"s"):q.willing?(q.affordable?(q.starting?"Starter":"Reserve"):blocked):premium.willing?(premium.affordable?"Premium only":blocked):q.reason.StartsWith("Current club")?"Club won’t sell":"Not interested";
            Label(r,state,142,20,q.willing?cyan:muted);
            Key(r,"Profile",()=>OpenProfile(id),104,54);
            bool premiumOnly=!q.willing&&premium.willing;
            if(q.willing||premiumOnly)
                Key(r,premiumOnly?"+25% wage":transfer?"Buy":"Sign",()=>{if(transfer)career.BuyTransfer(id,premiumOnly);else career.Sign(id,premiumOnly);message=p.name+" signed";Show(page,false);},136,54,true,(premiumOnly?premium.affordable:q.affordable)&&!career.Busy);
        }
        int saleConfirmId=-1;
        string saleConfirmTerms="";
        int reviewAcademyPlayer=-1,reviewAcademyBuyer=-1;
        void AcademyBidTerms(int id)
        {
            var bids=career.AcademyBids(id).ToArray();
            if(bids.Length==0)return;
            Section(content,"ACADEMY RIGHTS OFFERS");
            foreach(var offer in bids)
            {
                bool review=reviewAcademyPlayer==id&&reviewAcademyBuyer==offer.buyer;
                var row=Line(content,83,raised);
                var club=career.Data.teams[offer.buyer];
                string until="Week "+(offer.closes%1000+1);
                Label(row,club.name+" · $"+offer.fee.ToString("N0")+"\n"+offer.reason+" · expires "+until,-1,22,text,1);
                if(review)
                {
                    Key(row,"Keep prospect",()=>{reviewAcademyPlayer=-1;Show("Player profile",false);},151,52);
                    Key(row,"Confirm rights sale",()=>{
                        career.SellAcademyRights(id,offer.buyer);reviewAcademyPlayer=-1;
                        message="Academy rights sold to "+club.tag+"  ·  +$"+offer.fee.ToString("N0");
                        Show("Academy");
                    },219,54,true,!career.Busy);
                }
                else Key(row,"Review sale",()=>{reviewAcademyPlayer=id;reviewAcademyBuyer=offer.buyer;Show("Player profile",false);},156,53,true,!career.Busy);
            }
        }
        void Profile()
        {
            if(profileId<0){Show("Squad");return;}var p=career.Data.players[profileId];int id=p.id;
            Heading(p.name,NativeCareer.Roles[p.role]+"  ·  "+p.age+" years  ·  "+p.champion+"  ·  "+p.Report);
            var top=Line(content,102);Label(top,p.Overall.ToString(),95,48,gold);Label(top,NativeCareer.Trainers[p.trainer],-1,28,cyan,1);Label(top,"$"+p.salary.ToString("N0")+" / year\n"+p.years+" years remaining",320,25,text);
            if(p.team==career.Data.club)
            {
                if(NativeCareer.ConditionPenalty(p)>0)Caption(content,NativeCareer.ConditionText(p)+" · −"+NativeCareer.ConditionPenalty(p)+" effective match rating",23,gold,48);
                var regular=career.ExtensionOffer(id);var premium=career.ExtensionOffer(id,true);
                if(regular.wage>0)
                {
                    var termsRow=Line(content,58);
                    Label(termsRow,"EXTEND 1 YEAR · FEE / ANNUAL WAGE",-1,21,cyan,1);
                    foreach(var extensionTerms in new[]{regular,premium})
                    {
                        bool extra=extensionTerms==premium;
                        Key(termsRow,"$"+extensionTerms.fee.ToString("N0")+" fee / $"+extensionTerms.wage.ToString("N0")+" wage",()=>
                        {
                            message=career.Renew(id,extra)?p.name+" extended for one year.":p.name+" declined. "+extensionTerms.reason+". No fee charged.";
                            Show("Player profile",false);
                        },290,50,false,extensionTerms.affordable&&!career.Busy);
                    }
                }
                else Caption(content,regular.reason,22,muted,36);
                if(career.Club.bench.Contains(id))Key(top,"Release",()=>{career.Release(id);Show("Squad");},130);
                var list=Line(content,58);
                string listing=p.transferListed?"Listed · asking $"+career.TransferAskingPrice(id).ToString("N0"):
                    p.extensionRefusedYear==career.Data.year?"Extension rejected · listed bids will be 20% of the normal fee":"Not transfer-listed";
                Label(list,listing,-1,22,p.transferListed?gold:muted,1);
                Key(list,p.transferListed?"Remove listing":"List for transfer",()=>
                {
                    career.SetTransferListing(id,!p.transferListed);saleConfirmId=-1;Show("Player profile",false);
                },204,50,false,!career.Busy);
                var offer=career.SaleOffer(id);
                var sale=Line(content,86);
                string terms=offer.source+"  /  $"+offer.fee.ToString("N0")+"\n"+offer.reason;
                bool confirming=saleConfirmId==id&&saleConfirmTerms==terms;
                Label(sale,offer.willing?"Transfer bid · "+terms:"Transfer bid · "+offer.reason,-1,22,offer.leavesVacancy?gold:muted,1);
                if(offer.willing&&!confirming)Key(sale,"Review sale",()=>{saleConfirmId=id;saleConfirmTerms=terms;Show("Player profile",false);},170,53,true,!career.Busy);
                if(offer.willing&&confirming)
                {
                    Key(sale,"Cancel",()=>{saleConfirmId=-1;Show("Player profile",false);},110,53);
                    Key(sale,offer.leavesVacancy?"Sell, leave vacancy":"Confirm sale",()=>
                    {
                        career.SellTransfer(id,offer.leavesVacancy);saleConfirmId=-1;
                        message=p.name+" transferred for $"+offer.fee.ToString("N0")+". "+offer.reason;Show("Squad");
                    },220,53,true,!career.Busy);
                }
            }
            if(career.Data.youth.Contains(id))AcademyBidTerms(id);
            if(p.team==career.Data.club||p.team<0)
            {
                string newName=p.name;Field(content,"Nickname",p.name,v=>newName=v,16);
                Key(content,"Rename player",()=>{career.Rename(id,newName);Show("Player profile",false);},-1,52);
            }
            Caption(content,"ATTRIBUTE PROFILE",22,gold,35);
            for(int i=0;i<14;i++){var r=Line(content,51);Label(r,career.Seed.roles[p.role].names[i],265,23,muted);var track=Box(r,"Attribute bar",new Color(.12f,.23f,.31f));Layout(track,15,-1,1);var bar=Box(track,"Value",p.ratings[i]>=85?gold:cyan);bar.anchorMin=Vector2.zero;bar.anchorMax=new Vector2(p.ratings[i]/100f,1);bar.offsetMin=bar.offsetMax=Vector2.zero;Label(r,p.ratings[i].ToString(),75,25,text);}
            Caption(content,"CAREER STATISTICS",22,gold,35);Caption(content,p.games+" games  ·  "+p.kills+"/"+p.deaths+"/"+p.assists+" KDA  ·  "+p.cs+" CS  ·  "+p.wards+" wards  ·  "+p.damage.ToString("N0")+" damage",25,text,60);
            bool transfer=profileBack=="Transfers"&&p.team>=0&&p.team!=career.Data.club;
            if(transfer||career.Data.market.Contains(id)||career.Data.youth.Contains(id))
            {
                var quote=career.RecruitmentOffer(id);var premium=career.RecruitmentOffer(id,true);
                bool extra=!quote.willing&&premium.willing;
                if(extra)quote=premium;
                var action=Line(content,86);
                Label(action,quote.willing?quote.reason+"  /  $"+quote.wage.ToString("N0")+" per year":quote.reason,-1,22,muted,1);
                if(quote.willing)Key(action,(extra?"+25% wage":"Sign")+" · $"+quote.fee.ToString("N0"),()=>{if(transfer)career.BuyTransfer(id,extra);else career.Sign(id,extra);Show("Squad");},260,55,true,quote.affordable&&!career.Busy);
            }
        }
        void Training()
        {
            Heading("Development centre","Automatic weekly training, with optional individual focus");
            if(career.Data.lastBreakouts!=null&&career.Data.lastBreakouts.Count>0)
            {
                Section(content,"BREAKOUT SEASONS");
                foreach(var report in career.Data.lastBreakouts)Caption(content,report,23,gold,37);
            }
            Section(content,"LATEST WEEKLY REPORT");
            if(career.Data.lastTraining.Count==0)Caption(content,"No improvements recorded yet.",23,muted,38);
            else foreach(string line in career.Data.lastTraining)Caption(content,line,23,text,36);
            Section(content,"WEEKLY PRACTICE PLAN");
            var practice=Line(content,70);
            for(int i=0;i<NativeCareer.PracticePlans.Length;i++)
            {
                int n=i;Key(practice,NativeCareer.PracticePlans[i],()=>{career.SetPractice(n);Show("Training",false);},-1,53,career.Data.practice==i,!career.Busy);
            }
            Caption(content,NativeCareer.PracticeDetails[Mathf.Clamp(career.Data.practice,0,NativeCareer.PracticeDetails.Length-1)],22,cyan,49);
            Section(content,"TEAM BUILDING  /  COHESION "+career.Data.cohesion+" / 60");
            for(int i=0;i<NativeCareer.TeamActivities.Length;i++)
            {
                int a=i;int cost=NativeCareer.TeamActivityCosts[a];
                var row=Line(content,66);Label(row,NativeCareer.TeamActivities[a],255,25,text,1);
                Label(row,NativeCareer.TeamActivityDetails[a],-1,22,muted,1);
                Key(row,career.CurrentTeamActivity==a+1?"Booked":"$"+cost.ToString("N0"),
                    ()=>{career.TeamBuild(a);Show("Training",false);},151,49,career.CurrentTeamActivity==a+1,
                    career.CanTeamBuild&&career.Data.cash>=cost);
            }
            Section(content,"INDIVIDUAL TRAINING");
            Key(content,"Set everyone to Auto",()=>{career.AutoAll();Show(page,false);},-1,54,true);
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
            Heading("Game plan","Set your default approach or prepare a one-opponent plan.");
            bool opponent=career.Opponent>=0;
            var state=Line(content,110,new Color(.042f,.073f,.116f),4);
            Metric(state,"DEFAULT",NativeCareer.Plans[career.Data.plan],gold);
            Metric(state,"ACTIVE FOR NEXT MATCH",NativeCareer.Plans[career.ActivePlan],cyan);
            if(opponent)
                Caption(content,career.StaffLevel(2)>0?"Analyst · Opponent favours "+NativeCareer.Plans[career.EnemyPlan]:"Opponent plan unknown · Hire an analyst to reveal it.",24,muted,50);
            for(int i=0;i<NativeCareer.Plans.Length;i++)
            {
                int p=i;var r=Line(content,90,p==career.ActivePlan?raised:panel);
                var info=Node(r,"Strategy description");Layout(info,65,-1,1);Column(info,1,1);
                var title=Caption(info,NativeCareer.Plans[i],27,text,34);title.fontStyle=FontStyle.Bold;
                Caption(info,planPitch[i],21,muted,49);
                Key(r,"Default",()=>{career.SetPlan(p,false);Show(page,false);},148,54,career.Data.plan==i,!career.Busy);
                Key(r,"This opponent",()=>{career.SetPlan(p,true);Show(page,false);},176,54,career.ActivePlan==i,opponent&&!career.Busy);
            }
            Key(content,"Open draft room",()=>Show("Draft"),-1,64,true,career.Ready&&opponent&&string.IsNullOrEmpty(career.Data.pending));
        }
        void Staff()
        {
            Heading("Staff & operations","Hire specialists by department. Weekly wages come from the club budget.");
            var tabs=Line(content,70);
            var groups=new[]{"Coaching & scouting","Business & venue"};
            for(int i=0;i<groups.Length;i++){int group=i;Key(tabs,groups[i],()=>{staffSection=group;Show("Staff",false);},-1,55,staffSection==i);}
            int first=staffSection==0?0:4;
            int last=staffSection==0?4:NativeCareer.StaffRoles.Length;
            for(int i=first;i<last;i++)
            {
                int role=i;var member=career.Data.staff.FirstOrDefault(x=>x.role==role);
                var r=Line(content,98);
                var detail=Node(r,"Staff department");Layout(detail,72,-1,1);Column(detail,1,1);
                var title=Caption(detail,NativeCareer.StaffRoles[i],26,text,36);title.fontStyle=FontStyle.Bold;
                Caption(detail,NativeCareer.StaffAbout[i],21,muted,43);
                Label(r,member==null?"Vacant":member.name+" / "+NativeCareer.StaffProfiles[Mathf.Clamp(member.profile,0,NativeCareer.StaffProfiles.Length-1)]+"\n$"+member.wage.ToString("N0")+" per week",284,21,member==null?muted:cyan);
                Key(r,"View offers",()=>{staffRole=role;staffTier=0;StaffOffers();},162,54,false,!career.Busy);
                if(member!=null)
                {
                    Key(r,"Dismiss",()=>{career.Dismiss(role);Show(page,false);},128,54,false,!career.Busy);
                    var ratings=career.StaffRatings(member);var labels=NativeCareer.StaffAttributesFor(role);var matrix=Line(content,51,new Color(.054f,.087f,.132f),8);
                    for(int stat=0;stat<labels.Length;stat++)
                        Label(matrix,labels[stat]+"  "+ratings[stat],-1,21,stat==Array.IndexOf(ratings,ratings.Max())?cyan:muted,1);
                }
            }
        }
        void StaffOffers()
        {
            Clear(content);Heading(NativeCareer.StaffRoles[staffRole],NativeCareer.StaffAbout[staffRole]);
            var tierTabs=Line(content,70);
            Key(tierTabs,"Back to staff",()=>Show("Staff",false),190,54);
            for(int i=0;i<staffTerms.Length;i++)
            {
                int rank=i;Key(tierTabs,staffTerms[i],()=>{staffTier=rank;StaffOffers();},-1,54,staffTier==i);
            }
            var board=Line(content,448,new Color(.042f,.073f,.116f),4);
            for(int i=0;i<NativeCareer.StaffProfiles.Length;i++)
            {
                int candidate=i;int rank=staffTier;
                var o=career.Offer(staffRole,rank,candidate);
                var card=Card(board,NativeCareer.StaffProfiles[candidate]);
                Section(card,NativeCareer.StaffProfiles[candidate].ToUpperInvariant());
                var name=Caption(card,o.name,27,text,35);name.fontStyle=FontStyle.Bold;
                Caption(card,NativeCareer.StaffProfileDetails[candidate],21,muted,51);
                var values=career.StaffRatings(o);var labels=NativeCareer.StaffAttributesFor(staffRole);
                for(int stat=0;stat<labels.Length;stat++)
                {
                    var r=Node(card,"Staff attribute");Layout(r,27);Row(r,4);
                    Label(r,labels[stat],-1,21,muted,1);
                    Label(r,values[stat].ToString(),45,22,values[stat]==values.Max()?cyan:text);
                }
                Caption(card,"$"+o.fee.ToString("N0")+" fee  /  $"+o.wage.ToString("N0")+" per week",21,gold,37);
                Key(card,"Hire candidate",()=>{career.Hire(staffRole,rank,candidate);message=o.name+" hired";Show("Staff",false);},-1,55,true,!career.Busy&&career.Data.cash>=o.fee);
            }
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
            if(m.laneStats&&m.players.Length==10)
            {
                Section(content,"ADC DEATHS IN BOT LANE BEFORE 15:00");
                foreach(var adc in new[]{m.players[3],m.players[8]})
                    Caption(content,adc.name+"  ·  "+adc.laneDeaths+" total  |  "+adc.lanePositioning+" positioning  |  "+
                        adc.laneCover+" missed cover  |  "+adc.laneGank+" jungle pressure  |  "+adc.laneDuel+" outplayed",23,cyan,48);
            }
            foreach(var p in m.players){var r=Line(content,63);Label(r,NativeCareer.Roles[p.role],80,22,cyan);Label(r,p.name+"  /  "+p.champion,-1,24,text,1);Label(r,p.kills+"/"+p.deaths+"/"+p.assists,115,25,gold);Label(r,p.cs+" CS",105,22,muted);Label(r,p.damage+" DMG",145,22,muted);Label(r,p.wards+" W",90,22,muted);}
        }
        void Draft()
        {
            var draft=career.Draft();
            var them=career.Data.teams[career.Opponent];
            var h=Line(content,82,raised);
            string phase=draft.Complete?"READY TO PLAY":(draft.Side==0?"YOUR TURN":"OPPONENT TURN")+"  /  "+(draft.Ban?"BAN":"PICK")+"  "+(draft.Moves.Count+1)+" OF 20";
            Label(h,phase,-1,25,draft.Side==0?cyan:gold,1);
            Label(h,career.Club.tag+"  vs  "+them.tag,235,24,text);
            if(!draft.Complete)
            {
                Key(h,"Auto next",()=>{draft.Auto();Show("Draft",false);},147,54);
                Key(h,"Auto finish",()=>{draft.Finish();career.Data.draft=new List<NativeDraftMove>(draft.Moves);career.Save();Show("Draft",false);},154,54,true);
            }
            Key(h,"Reset",()=>{career.ResetDraft();Show("Draft",false);},96,54,false,draft.Moves.Count>0);

            var picks=Line(content,143,new Color(.042f,.073f,.116f),4);
            for(int role=0;role<5;role++)
            {
                var cell=Card(picks,NativeCareer.Roles[role]);Section(cell,NativeCareer.Roles[role]);
                Caption(cell,draft.Picks[0][role]??"—",23,cyan,28);
                Caption(cell,draft.Picks[1][role]??"—",23,red,28);
            }
            if(draft.Complete)
            {
                var ready=Line(content,76);
                Key(ready,"Watch live match",Watch,-1,56,true);
                Key(ready,"Quick result",()=>{career.Advance();Show("Overview");},-1,56);
            }
            else
            {
                var tabs=Line(content,66);for(int i=0;i<5;i++){int role=i;Key(tabs,NativeCareer.Roles[i],()=>{draftRole=role;Show("Draft",false);},-1,53,draftRole==i);}
                var options=draft.Options(draftRole).OrderBy(x=>x.name).ToArray();
                if(draft.Side!=0)Caption(content,"Opponent to act. Tap Auto next to continue.",24,muted,47);
                else if(options.Length==0)Caption(content,"Choose another role. This one has no available picks.",23,muted,46);
                var starter=career.Club.roster[draftRole]>=0?career.Data.players[career.Club.roster[draftRole]]:null;
                foreach(var x in options)
                {
                    bool comfort=starter!=null&&starter.champion==x.name;
                    var row=Line(content,67);
                    Label(row,x.name,-1,26,text,1);
                    Label(row,comfort?"COMFORT PICK":"",212,19,cyan);
                    Label(row,styles[x.style],182,22,muted);
                    Key(row,draft.Ban?"Ban":"Lock pick",()=>{if(draft.Side==0&&draft.Lock(x.role,x.name))Show("Draft",false);},151,51,true,draft.Side==0);
                }
            }
            var bans=draft.Moves.Where(m=>m.ban).Select(m=>m.champion).ToArray();
            Section(content,"BAN LOG");
            Caption(content,bans.Length==0?"No bans yet":string.Join("  ·  ",bans),22,muted,76);
        }
        void Watch()
        {
            string packet=career.Prepare();
            var host=new GameObject("Native match director");host.transform.SetParent(transform,false);
            var next=host.AddComponent<MatchViewer>();
            try
            {
                next.Closed+=CompleteMatch;next.Abandoned+=LeaveMatch;next.Coach=career.CoachMatch;
                next.LoadMatch(packet);
            }
            catch
            {
                host.SetActive(false);Destroy(host);
                throw;
            }
            viewer=next;watching=true;canvas.gameObject.SetActive(false);
            lobby.gameObject.SetActive(false);lobbyRig.SetActive(false);
        }
        void LeaveMatch(){if(!watching)return;watching=false;viewer.gameObject.SetActive(false);Destroy(viewer.gameObject);viewer=null;lobby.gameObject.SetActive(true);lobbyRig.SetActive(true);canvas.gameObject.SetActive(true);Show("Overview");}
        void CompleteMatch(){if(!watching)return;try{career.Advance();}catch(Exception e){message=e.Message;Debug.LogException(e);}LeaveMatch();}
    }
}

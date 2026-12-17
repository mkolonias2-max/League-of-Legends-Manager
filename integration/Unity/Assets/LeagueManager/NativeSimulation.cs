using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    // One deterministic simulation supplies both the native career ledger and the
    // broadcast. No outcome is decided by the viewer, and no static sample is used.
    public static class NativeSimulation
    {
        static readonly string[] Lanes={"top lane","mid lane","bot lane","river"};
        static readonly int[] LaneRole={0,2,3};
        static readonly string[] Elements={"sun","cut","cut","void","storm","volley","volley","star"};
        static readonly int[] Health={2420,2110,1970,1680,1760,1650,1580,1620};
        static readonly string[] Skills={"Teamfighting","Mechanics","Decision Making","Adaptability","Communication","Consistency","Champion Pool","Mental"};
        static readonly string[] ElementKeys={"fire","ice","beam","storm","tide","bloom","void","sun","wind","star"};
        static readonly string[] ElementGroups={
            "Annie|Brand|Shyvana|Rumble|Ziggs|Corki|Gangplank","Anivia|Ashe|Lissandra|Nunu|Sejuani|Trundle","Lux|Viktor|Xerath|Lucian|Jayce|Heimerdinger|Leona",
            "Volibear|Kennen|Blitzcrank|Ryze|Vi|Ezreal|Zilean","Nami|Fizz|Nautilus|Gragas","Zyra|Maokai|Teemo|Cassiopeia|Twitch|Singed|Kog'Maw|Zac|Elise",
            "Malzahar|Veigar|Syndra|Morgana|Kassadin|Karthus|Kha'Zix|Cho'Gath|Nocturne|Fiddlesticks|Swain|Vladimir|Thresh","Kayle|Aatrox|Garen|Nasus|Pantheon|Renekton|Sivir|Galio|Taric",
            "Janna|Riven|Quinn|Wukong|Lee Sin","Ahri|Soraka|Sona|Lulu|Karma|Diana|LeBlanc|Orianna|Twisted Fate|Shen"};
        static readonly Dictionary<string,string[]> Abilities=new Dictionary<string,string[]>{
            {"fire",new[]{"Flare rush","Cinder storm","Wildfire"}},{"ice",new[]{"Frostbite","Glacial spires","Deep freeze"}},{"beam",new[]{"Light pulse","Prism lance","Solar laser"}},
            {"storm",new[]{"Surge","Chain lightning","Thunderhead"}},{"void",new[]{"Nightfall","Gravity well","Dark eclipse"}},{"bloom",new[]{"Briar sting","Thorn garden","Venom bloom"}},
            {"wind",new[]{"Crosswind","Gale arc","Cyclone"}},{"tide",new[]{"Riptide","Whirlpool","Tidal surge"}},{"sun",new[]{"Sunburst","Solar crest","Daybreak"}},
            {"star",new[]{"Starfall","Astral pulse","Supernova"}},{"cut",new[]{"Rush","Crescent arc","Final strike"}},{"volley",new[]{"Swift shot","Star volley","Piercing rain"}}};
        static float Avg(NativePlayer p,params int[] keys)=>keys.Sum(k=>p.ratings[k])/(float)keys.Length;
        static float Mean(NativePlayer[] t,params int[] keys)=>t.Average(p=>Avg(p,keys));
        static float Lane(NativePlayer[] t,int role,int min)
        {
            var p=t[role];float core=Avg(p,0,1,4,7);
            if(role==0)return core*.42f+Avg(p,8,9,10)*.43f+Avg(p,11,12,13)*.15f;
            if(role==2)return core*.4f+Avg(p,8,9,10)*.45f+Avg(p,11,12,13)*.15f;
            return core*.25f+Avg(p,8,9,10,11)*.36f+Avg(t[4],10,11,8,0)*.24f+(min>=22?p.ratings[13]:p.ratings[8])*.15f;
        }
        static float Jungle(NativePlayer[] t)=>Avg(t[1],8,9,10,12,0,1)*.8f+Avg(t[1],3,5)*.2f;
        static float Fight(NativePlayer[] t,int m)=>Mean(t,2,0,1,3,7,5)*.42f+Avg(t[3],9,10,11,13)*(m>=22?.17f:.13f)+Avg(t[4],10,11,13)*.13f+Avg(t[0],12,13)*.09f+Avg(t[2],12,13,11)*.1f+Avg(t[1],10,9,11)*.09f;
        static float Objective(NativePlayer[] t)=>Avg(t[1],11,13,9)*.42f+Avg(t[4],8,9,13,12)*.24f+t[3].ratings[12]*.18f+Mean(t,1,3)*.16f;
        static float Bonus(int plan,int min,int lane,string kind)
        {
            if(plan==1&&min<15)return 5;if(plan==2)return min>=24?6:min<12?-2:0;if(plan==3&&kind=="objective")return 7;
            if(plan==4&&lane==0&&min>=14)return 7;if(plan==5&&(lane==2||kind=="fight"))return 5;if(plan==6&&lane==1)return 7;return 0;
        }
        static int Style(NativeCareer c,int role,string pick)=>c.Seed.champions.FirstOrDefault(x=>x.role==role&&x.name==pick)?.style??1;
        static double Normal(System.Random r)=>r.NextDouble()+r.NextDouble()+r.NextDouble()+r.NextDouble()-2;
        static int Winner(System.Random r,float diff)=>r.NextDouble()<Mathf.Clamp(1/(1+Mathf.Exp(-diff/13)),.1f,.9f)?0:1;
        static int Gold(Participant[] p,int side){int sum=0;for(int i=side*5;i<side*5+5;i++)sum+=p[i].gold;return sum;}
        static Participant Copy(Participant p)=>new Participant{id=p.id,role=p.role,name=p.name,champion=p.champion,kills=p.kills,deaths=p.deaths,assists=p.assists,cs=p.cs,wards=p.wards,damage=p.damage,gold=p.gold,laneDeaths=p.laneDeaths,lanePositioning=p.lanePositioning,laneCover=p.laneCover,laneGank=p.laneGank,laneDuel=p.laneDuel};
        static string[][] DraftAutomatically(NativeCareer c,NativePlayer[][] teams,int[] plans,System.Random r)
        {
            var used=new HashSet<string>();var picks=new[]{new string[5],new string[5]};
            for(int role=0;role<5;role++)for(int s=0;s<2;s++)
            {
                var p=teams[s][role];var pool=c.Seed.champions.Where(x=>x.role==role&&!used.Contains(x.name)).ToArray();
                var pick=pool.OrderByDescending(x=>r.NextDouble()*5+(p.champion==x.name?2:0)+StyleBonus(plans[s],x.style)).First();
                picks[s][role]=pick.name;used.Add(pick.name);
            }
            return picks;
        }
        static int StyleBonus(int plan,int style)
        {return plan==1&&(style==1||style==3)?4:plan==2&&style==6?6:plan==3&&(style==0||style==4)?5:plan==4&&style==2?7:plan==5&&(style==6||style==7)?6:plan==6&&(style==3||style==4)?5:0;}
        sealed class Elimination{public int source,target;public int[] assists;}
        static string Kill(Participant[] p,NativePlayer[][] teams,System.Random rng,int side,int lane,bool group,List<Elimination> ledger,HashSet<int> dead)
        {
            int[] roles=group?new[]{0,1,2,3,4}:lane==0?new[]{0,1}:lane==1?new[]{2,1}:new[]{3,4,1};
            int src=side*5+roles[rng.Next(roles.Length)],dst=(1-side)*5+roles[rng.Next(roles.Length)];
            if(group&&rng.NextDouble()<.45)src=side*5+3;
            if(dst%5==3&&rng.NextDouble()<teams[1-side][4].ratings[10]/175f)dst=(1-side)*5+4;
            while(dead.Contains(src))src=side*5+(src%5+1)%5;
            while(dead.Contains(dst))dst=(1-side)*5+(dst%5+1)%5;
            dead.Add(dst);p[src].kills++;p[src].gold+=300;p[src].damage+=rng.Next(500,1201);p[dst].deaths++;
            var assists=new List<int>();foreach(int role in roles){int i=side*5+role;if(i!=src&&!dead.Contains(i)&&rng.NextDouble()<(group?.72:.46)){assists.Add(i);p[i].assists++;p[i].gold+=75;p[i].damage+=rng.Next(150,501);}}
            ledger.Add(new Elimination{source=src,target=dst,assists=assists.ToArray()});return p[src].name+" eliminated "+p[dst].name;
        }
        static Snapshot Frame(int minute,Participant[] p,int[] kills,int[] towers,int[] dragons,int[] barons,int[] lanes,float[] pressure,string kind,string headline,int side,int lane)
        {
            return new Snapshot{time=minute*60,players=p.Select(Copy).ToArray(),kills=(int[])kills.Clone(),gold=new[]{Gold(p,0),Gold(p,1)},towers=(int[])towers.Clone(),dragons=(int[])dragons.Clone(),barons=(int[])barons.Clone(),laneTowers=(int[])lanes.Clone(),pressure=(float[])pressure.Clone(),kind=kind,headline=headline,side=side,lane=lane,encounter="",securedBy=-1,casts=Array.Empty<Spell>(),hp=Array.Empty<int>()};
        }
        public static MatchPacket Play(NativeCareer c,int a,int b,int pa,int pb,string[][] picks,int seed,int coachFirst=0,int coachSecond=0,bool objectiveSteals=true)
        {
            var rng=new System.Random(seed);var teams=new[]{c.Lineup(a,a==c.Data.club),c.Lineup(b,b==c.Data.club)};int[] plans={pa,pb};
            if(picks==null)picks=DraftAutomatically(c,teams,plans,rng);
            var p=new Participant[10];float[] variance=new float[2],early=new float[2],late=new float[2],obj=new float[2],fights=new float[2],split=new float[2],jungle=new float[2];var laneMods=new float[2,3];
            for(int s=0;s<2;s++)
            {
                variance[s]=(float)Normal(rng)*Mathf.Clamp((100-Mean(teams[s],4,7))/7,1.3f,8)+(Mean(teams[s],6,5)-75)*.12f;
                for(int role=0;role<5;role++)
                {
                    var q=teams[s][role];string name=picks[s][role];p[s*5+role]=new Participant{id=q.id,name=q.name,role=role,champion=name,gold=500};
                    int style=Style(c,role,name);float comfort=name==q.champion?1.3f:0;
                    early[s]+=(style==1||style==3||style==5?1.6f:0)+comfort*.2f;
                    late[s]+=(style==6||style==7?1.8f:0)+comfort*.25f;
                    fights[s]+=(style==0||style==4||style==7?1.5f:0)+comfort*.2f;
                    obj[s]+=style==0||style==4?1.4f:0;split[s]+=style==2?2.8f:0;
                    jungle[s]+=role==1&&style==1?2.1f:0;
                    int l=role==0?0:role==2?1:2;laneMods[s,l]+=(style==1||style==5?1.5f:0)+comfort;
                }
            }
            int[] kills=new int[2],towers=new int[2],dragons=new int[2],barons=new int[2],lanes=new int[6];float[] pressure=new float[3];
            var frames=new List<Snapshot>{Frame(0,p,kills,towers,dragons,barons,lanes,pressure,"start","Champions leave the fountain",-1,3)};
            int winner=-1;
            for(int minute=1;minute<=46;minute++)
            {
                for(int s=0;s<2;s++)for(int role=0;role<5;role++)
                {
                    var q=teams[s][role];var st=p[s*5+role];int cs=Mathf.RoundToInt(Mathf.Clamp(4+q.ratings[8]*.065f+(float)Normal(rng)*2,2,13));
                    if(role==1)cs=Math.Max(2,cs-2);if(role==4)cs=rng.Next(0,3);if(minute<3)cs=Math.Max(0,cs-3);
                    st.cs+=cs;if(rng.NextDouble()<(role==4?q.ratings[8]/80f:.15+q.ratings[1]*.002))st.wards++;
                    st.gold+=95+cs*20+(role==4?60:0);st.damage+=Mathf.RoundToInt(Mathf.Max(15,(role==3?Avg(q,11,10):Avg(q,0,2))*3.1f+(float)Normal(rng)*150));
                }
                int playerSide=a==c.Data.club?1:b==c.Data.club?-1:0;
                int practice=playerSide==0?0:c.Data.practice;
                int retreat=playerSide==0?0:c.CurrentTeamActivity;
                int order=minute>NativeCareer.CoachingMinutes[1]&&coachSecond>0?coachSecond:
                    minute>NativeCareer.CoachingMinutes[0]?coachFirst:0;
                float gold=(Gold(p,0)-Gold(p,1))/1200f,form=variance[0]-variance[1];int lane=rng.Next(0,3),roleLane=LaneRole[lane];
                if(retreat==2)form=playerSide*(variance[playerSide==1?0:1]*.70f-variance[playerSide==1?1:0]+2);
                float tempo=Mathf.Lerp(early[0]-early[1],late[0]-late[1],Mathf.Clamp01((minute-12)/10f));
                float laneDiff=Lane(teams[0],roleLane,minute)-Lane(teams[1],roleLane,minute)+laneMods[0,lane]-laneMods[1,lane]+tempo+form+gold*.45f+Bonus(pa,minute,lane,"lane")-Bonus(pb,minute,lane,"lane");
                if(lane!=1&&minute>=12)laneDiff+=split[0]-split[1];
                laneDiff+=playerSide*(practice==1?5:practice==2?-3:practice==3?-2:practice==4?-2:0);
                if(order==2&&lane!=1)laneDiff-=4;
                if(order==3)laneDiff-=3;
                if(order==4&&lane!=1)laneDiff+=9;
                float fight=Fight(teams[0],minute)-Fight(teams[1],minute)+fights[0]-fights[1]+tempo;
                float objective=Objective(teams[0])-Objective(teams[1])+obj[0]-obj[1];
                fight+=playerSide*(practice==3?6:practice==4?-3:0)+(order==2?10:order==4?-6:0);
                fight+=playerSide*(c.Data.cohesion*.08f+(retreat==3?5:0));
                objective+=playerSide*((practice==2?7:practice==1?-4:0)+(retreat==1?4:0))+(order==3?12:order==4?-4:0);
                float jdiff=Jungle(teams[0])-Jungle(teams[1])+jungle[0]-jungle[1];
                pressure[lane]=Mathf.Clamp(pressure[lane]*.85f+laneDiff*.028f+(float)Normal(rng)*.23f,-1,1);
                string kind="farm",headline="Farming and vision control in "+Lanes[lane];int side=-1;
                var ledger=new List<Elimination>();var dead=new HashSet<int>();double roll=rng.NextDouble();bool stolen=false;
                if(minute>=5&&minute%5==0)
                {
                    side=Winner(rng,objective+fight*.35f+form+gold+Bonus(pa,minute,3,"objective")-Bonus(pb,minute,3,"objective"));lane=3;
                    kind=minute>=23&&minute%10==0?"baron":"dragon";
                    if(objectiveSteals)
                    {
                        // Test the challenger’s timing against the controlling jungler.
                        // A separate roll leaves earlier moments stable when coaching.
                        int challenger=1-side;
                        float smiteEdge=(Avg(teams[challenger][1],9,12)-Avg(teams[side][1],9,12))*.003f;
                        float mapEdge=objective*(side==0?1:-1)*.0019f;
                        float stealChance=Mathf.Clamp(.18f+smiteEdge-mapEdge,.035f,.31f);
                        stolen=new System.Random(NativeCareer.Hash(seed+"/contest/"+minute)).NextDouble()<stealChance;
                        if(stolen)side=challenger;
                    }
                    if(kind=="baron")barons[side]++;else dragons[side]++;
                    headline=(kind=="baron"?"Baron":"Dragon")+(stolen?" stolen":" secured");
                    for(int i=side*5;i<side*5+5;i++)p[i].gold+=100;
                    if(roll<.7){headline+=" · "+Kill(p,teams,rng,side,lane,true,ledger,dead);kills[side]++;}
                }
                else if(minute>=12&&roll<.38)
                {
                    kind="fight";side=Winner(rng,fight+form+gold+(dragons[0]-dragons[1])*1.8f+Bonus(pa,minute,lane,"fight")-Bonus(pb,minute,lane,"fight"));
                    int n=rng.Next(1,4);for(int i=0;i<n;i++){headline=Kill(p,teams,rng,side,lane,true,ledger,dead);kills[side]++;}
                    if(rng.NextDouble()<.48){Kill(p,teams,rng,1-side,lane,true,ledger,dead);kills[1-side]++;}headline="Teamfight · "+headline;
                }
                else if(minute>=3&&roll<.47)
                {
                    kind=rng.NextDouble()<.48?"gank":"kill";side=Winner(rng,laneDiff+(kind=="gank"?jdiff*.58f:0));
                    headline=Kill(p,teams,rng,side,lane,false,ledger,dead);kills[side]++;
                    if(minute<15&&lane==2&&ledger[0].target%5==3)
                    {
                        int victim=ledger[0].target/5;var adc=p[ledger[0].target];adc.laneDeaths++;
                        float positioning=Mathf.Max(6,101-Avg(teams[victim][3],9,10,1));
                        float cover=Mathf.Max(6,101-Avg(teams[victim][4],10,8,1));
                        float external=kind=="gank"?42+Avg(teams[side][1],9,12)*.30f:0;
                        float duel=20+(laneDiff*(side==0?1:-1)>8?12:0);
                        float why=(new System.Random(NativeCareer.Hash(seed+"/adc/"+minute+"/"+victim))).Next(0,10000)/10000f*(positioning+cover+external+duel);
                        if(why<positioning)adc.lanePositioning++;
                        else if(why<positioning+cover)adc.laneCover++;
                        else if(why<positioning+cover+external)adc.laneGank++;
                        else adc.laneDuel++;
                    }
                }
                else if(minute>=7&&roll<.86)
                {
                    side=Winner(rng,laneDiff+pressure[lane]*8);int idx=side*3+lane;
                    if(lanes[idx]<3){lanes[idx]++;towers[side]++;kind="tower";headline="Turret destroyed in "+Lanes[lane];for(int i=side*5;i<side*5+5;i++)p[i].gold+=125;}
                    else{kind="push";headline="Inhibitor pressure in "+Lanes[lane];}
                }
                string encounter=kind=="dragon"||kind=="baron"||kind=="fight"?kind:"";int secured=side;
                float advantage=fight+form+(Gold(p,0)-Gold(p,1))/1000f+(towers[0]-towers[1])*2.4f+(barons[0]-barons[1])*4+(dragons[0]-dragons[1])*1.5f;
                if(minute>=25)
                {
                    int leader=advantage>=0?0:1;float end=Mathf.Clamp(.06f+(minute-25)*.024f+Mathf.Abs(advantage)*.004f,.05f,.88f);
                    if(towers[leader]>=6&&rng.NextDouble()<end||minute==46)
                    {winner=Winner(rng,advantage+(towers[0]-towers[1])*2);if(minute<46&&towers[winner]<5)winner=leader;towers[winner]=9;for(int j=0;j<3;j++)lanes[winner*3+j]=3;kind="nexus";headline="Nexus destroyed — victory";side=winner;lane=3;}
                }
                var f=Frame(minute,p,kills,towers,dragons,barons,lanes,pressure,kind,headline,side,lane);
                if(encounter!=""){f.objectiveStolen=stolen;Encounter(c,f,encounter,secured,ledger,rng);}
                frames.Add(f);if(winner>=0)break;
            }
            return new MatchPacket{format=1,winner=winner,coachingVersion=1,laneStats=true,objectiveSteals=objectiveSteals,coachFirst=coachFirst,coachSecond=coachSecond,teams=new[]{c.Data.teams[a].tag,c.Data.teams[b].tag},frames=frames.ToArray()};
        }
        static string Element(NativeCareer c,Participant p)
        {for(int i=0;i<ElementKeys.Length;i++)if(ElementGroups[i].Split('|').Contains(p.champion))return ElementKeys[i];return Elements[Style(c,p.role,p.champion)];}
        static void Encounter(NativeCareer c,Snapshot f,string kind,int winner,List<Elimination> kills,System.Random rng)
        {
            f.encounter=kind;f.securedBy=winner;bool objective=kind!="fight";var hp=new int[11];for(int i=0;i<10;i++)hp[i]=Health[Style(c,f.players[i].role,f.players[i].champion)];hp[10]=kind=="baron"?11800:7600;f.hp=hp;
            var health=(int[])hp.Clone();var casts=new List<Spell>();float t=1.28f;
            void Hit(int src,int dst,int amount,int wave=0,bool ko=false,string fx=null,string label=null)
            {
                fx=fx??Element(c,f.players[src]);label=label??Abilities[fx][Mathf.Clamp(wave,0,2)];
                amount=ko?health[dst]:Mathf.Clamp(amount,health[dst]-hp[dst],Math.Max(0,health[dst]-1));
                health[dst]-=amount;casts.Add(new Spell{src=src,dst=dst,amount=amount,after=health[dst],ko=ko,hit=t,duration=.72f,fx=fx,title=label});t+=.34f;
            }
            var order=Enumerable.Range(0,10).OrderBy(_=>rng.Next()).ToArray();int offset=rng.Next(0,5);
            foreach(int src in order)
            {
                int dst=(1-src/5)*5+(src%5+offset)%5;
                if(objective&&(src%5==1||src%5==3))dst=10;
                Hit(src,dst,dst==10?hp[10]*8/100:rng.Next(165,300));
            }
            if(objective){Hit(10,(1-winner)*5+1,352,0,false,kind=="dragon"?"fire":"void",kind=="dragon"?"Furnace breath":"Abyss pulse");}
            for(int s=0;s<2;s++)
            {
                int sup=s*5+4,friend=Enumerable.Range(s*5,5).OrderByDescending(i=>hp[i]-health[i]).First();
                Hit(sup,friend,-305,1,false,"heal","Vital pulse");Hit(s*5+2,objective?10:(1-s)*5+3,objective?hp[10]*12/100:405,1);
                Hit(s*5+3,objective?10:(1-s)*5+offset,objective?hp[10]*10/100:337,1);
            }
            foreach(var k in kills)
            {if(k.assists.Length>0)Hit(k.assists[0],k.target,394,1);t+=.26f;Hit(k.source,k.target,0,2,true);t+=.42f;}
            if(objective){Hit((f.objectiveStolen?1-winner:winner)*5+3,10,hp[10]*6/100,2);t+=.4f;Hit(winner*5+1,10,0,2,true,"smite",f.objectiveStolen?"Smite steal":"Smite");}
            f.casts=casts.ToArray();f.seconds=t+1.5f;
        }
    }
}

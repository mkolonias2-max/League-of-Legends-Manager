using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    [Serializable] public sealed class ClubSeed { public string name,tag,region; public int @base; public string[] roster; }
    [Serializable] public sealed class ChampionSeed { public string name; public int role,style; }
    [Serializable] public sealed class RoleSeed { public string[] names; }
    [Serializable] public sealed class LeagueSeed { public ClubSeed[] rows; public ChampionSeed[] champions; public RoleSeed[] roles; }
    [Serializable] public sealed class NativePlayer
    {
        public int id,role,age,team,potential,projection,trainer,years,salary,focus=-1;
        public string name,champion;
        public bool regionalTrialist,academyHomegrown,academyScouted,retired,transferListed;
        public int[] ratings=new int[14];
        public int fatigueWeeks,injuryWeeks,lastExtensionYear,extensionRefusedYear;
        public int games,kills,deaths,assists,cs,wards,damage,gold;
        public int seasonGames,seasonKills,seasonDeaths,seasonAssists,seasonCs,seasonWards,seasonDamage,seasonAdcLaneDeaths,seasonLaneSamples,seasonLaneResponsibility;
        public int Overall { get { float sum=0; for(int i=0;i<ratings.Length;i++)sum+=ratings[i]*(i<8?1f:1.35f);return Mathf.RoundToInt(sum/16.1f); } }
        public string Report => NativeCareer.Projections[Mathf.Clamp(projection,0,3)];
    }
    [Serializable] public sealed class NativeClub
    {
        public string name,tag,region; public int wins,losses;
        public int[] roster={-1,-1,-1,-1,-1};
        public List<int> bench=new List<int>();
        public float Rate=>wins/(float)Math.Max(1,wins+losses);
    }
    [Serializable] public sealed class NativeFixture { public int a,b; public NativeFixture(int a,int b){this.a=a;this.b=b;} }
    [Serializable] public sealed class NativeWeek { public List<NativeFixture> games=new List<NativeFixture>(); }
    [Serializable] public sealed class NativeStaff { public int role,rank,wage,fee,profile; public string name; public int[] attributes; }
    [Serializable] public sealed class NativeHistory { public int year,week,a,b,winner,minutes; public string stage; public bool laneStats; public int[] kills,gold; public Participant[] players; }
    [Serializable] public sealed class NativeChampion { public int year,team; }
    [Serializable] public sealed class NativePlan { public int opponent,plan; }
    [Serializable] public sealed class NativeDraftMove { public int side,role; public bool ban; public string champion; }
    [Serializable] public sealed class NativeSave
    {
        public int version=1,year=2026,week,club,cash=620000,plan,serial,scouted;
        public int financeIncome,financeCosts,boardAdvanceYear,boardDebt;
        public int academyIntakeYear,academyIntakeUsed;
        public int financeRulesVersion,expansionTransitionGrant,financeDebtPayment,financeMatchIncome;
        public int historicalSponsorSettlement;
        public uint rng=927381;
        public bool rerolled,regionalTrialistsIntroduced;
        public int practice,youthArrivalWeek=-1,seenYouthBatch,cohesion,teamActivity,teamActivityStamp;
        public List<int> latestYouth=new List<int>();
        public NativeClubEvent clubEvent;
        public int clubEventSeed;
        public List<AcademyRightBid> academyBids=new List<AcademyRightBid>();
        public List<NativeClubDeal> clubDeals=new List<NativeClubDeal>();
        public List<NativeClubTreasury> clubTreasuries=new List<NativeClubTreasury>();
        public bool clubMarketInitialized;
        public string stage="Regional",pending;
        public List<NativeClub> teams=new List<NativeClub>();
        public List<NativePlayer> players=new List<NativePlayer>();
        public List<int> market=new List<int>(),youth=new List<int>(),scoutedIds=new List<int>();
        public List<NativeWeek> schedule=new List<NativeWeek>();
        public List<NativeFixture> playoff=new List<NativeFixture>();
        public List<NativeHistory> history=new List<NativeHistory>();
        public List<NativeChampion> champions=new List<NativeChampion>();
        public List<NativeStaff> staff=new List<NativeStaff>();
        public List<NativePlan> opponentPlans=new List<NativePlan>();
        public List<NativeDraftMove> draft=new List<NativeDraftMove>();
        public List<string> lastTraining=new List<string>(),lastBreakouts=new List<string>();
        public List<string> clubRetirements=new List<string>(),leagueRetirements=new List<string>(),contractDepartures=new List<string>();
    }
    public sealed partial class NativeCareer
    {
        public static readonly string[] Roles={"TOP","JNG","MID","ADC","SUP"},Regions={"LCK","LPL","LEC","LCS","LCP","CBLOL"};
        public static readonly string[] Plans={"Balanced","Early aggression","Scale late","Objective control","Split push","Protect ADC","Play through mid"};
        public static readonly string[] Projections={"No standout projection","Showing great potential","Exciting prospect","Has potential to be special"};
        public static readonly string[] Trainers={"Exceptional trainer","Average trainer","Poor trainer"};
        public static readonly string[] StaffRoles={"Head coach","Development coach","Analyst","Scout","PR","Assistant GM","Mascot","Vendor girls"};
        public static readonly string[] StaffTiers={"Low cost","Standard","Higher budget"};
        public static readonly string[] StaffProfiles={"Specialist","Mentor","Operator"};
        public static readonly string[] StaffProfileDetails={"Higher job-specific impact","Adds weekly development","Reduces weekly operating costs"};
        public static readonly string[] PracticePlans={"Balanced","Lane drills","Objective setups","Teamfight lab","Academy focus"};
        public static readonly string[] PracticeDetails={"No match-day tradeoff","Better lane pressure, weaker neutral setups","Stronger neutral setups, less lane pressure","Stronger group fights, slower map pressure","More reserve development, less first-team preparation"};
        public static readonly string[] TeamActivities={"Replay workshop","Team outing","Weekend bootcamp"};
        public static readonly int[] TeamActivityCosts={9000,24000,51000};
        public static readonly string[] TeamActivityDetails={
            "+4 cohesion · better objective planning this week",
            "+8 cohesion · steadier execution under pressure this week",
            "+12 cohesion · better grouped fights this week"
        };
        public static readonly IReadOnlyList<int> CoachingMinutes=Array.AsReadOnly(new[]{8,19});
        public static readonly string[] CoachingCalls={"Stay the course","Force fights","Set up objectives","Pressure side lanes"};
        public static readonly string[] CoachingDetails={"Retain your pre-match plan","Stronger 5v5; weaker side lanes","Stronger river contests; weaker lane pressure","Stronger top and bot pressure; weaker 5v5"};
        static readonly string[][] StaffKeys={
            new[]{"Game planning","Adaptation","Team communication","Conflict management","Preparation"},
            new[]{"Talent development","Teaching","Feedback","Patience","Individual plans"},
            new[]{"Draft reading","Opponent scouting","Vision analysis","Pattern recognition","Reporting"},
            new[]{"Talent identification","Potential projection","Network","Role evaluation","Travel efficiency"},
            new[]{"Sponsorship","Media relations","Public speaking","Crisis response","Brand building"},
            new[]{"Negotiation","Contract literacy","Budget control","Roster planning","Organization"},
            new[]{"Crowd energy","Comedy","Stamina","Fan engagement","Reliability"},
            new[]{"Charisma","Efficiency","Beauty","Salesmanship","Reliability"}
        };
        public static string[] StaffAttributesFor(int role)=>StaffKeys[role];
        public static readonly string[] StaffAbout={"Teamfighting and decision making","Weekly development probability","Objective control, warding and plan intel","Additional youth reports","Weekly sponsorship income","Discounted contract fees","Mental and concession sales","Match-day concession sales"};
        static readonly int[] Wages={3100,2650,2150,1850,2600,1700,1380,2750};
        static readonly int[,] Perks={{2,4,6},{5,10,16},{3,6,9},{1,2,3},{5700,10400,18000},{12,24,40},{3,6,10},{7200,13400,22600}};
        static readonly string[] First={"Lina","Nico","Elio","Naomi","Elena","Jonas","Jun","Sami","Asha","Theo","Mina","Luca","Rin","Omar","Jae","Iris","Kian","Lena","Amir","Sora","Felix","Hana","Dario","Elif"};
        static readonly string[] Last={"Vega","Kim","Costa","Sato","Georgiou","Huang","Park","Kaya","Ivanov","Kato","Vale","Lyra","Kwon","Chen","Mora","Lee","Ruiz","Lim","Rao","Lin","Dias","Silva","Mei","Tan"};
        static readonly string[] Handles={"Aether","Arc","Ash","Beryl","Cipher","Cinder","Cobalt","Crux","Dawn","Drift","Echo","Ember","Fable","Flux","Glint","Haze","Iris","Jade","Kite","Lumen","Mica","Nova","Onyx","Orbit","Pulse","Quartz","Rune","Sable","Sol","Talon","Vesper","Vivid","Wisp","Zephyr"};
        static readonly string[] Ends={"ix","en","or","is","a","io","us","ex","in","ar","yx","on","el","ea","um","ai"};
        public readonly LeagueSeed Seed;
        public NativeSave Data {get;private set;}
        public int Slot {get;private set;}
        readonly string dir;
        public NativeClub Club=>Data.teams[Data.club];
        public bool Ready=>Club.roster.All(i=>i>=0);
        public bool Busy=>!string.IsNullOrEmpty(Data.pending)||Data.draft.Count>0;
        public IEnumerable<int> Contracted=>Club.roster.Where(i=>i>=0).Concat(Club.bench);
        public NativeCareer(string folder=null)
        {
            Seed=JsonUtility.FromJson<LeagueSeed>(Resources.Load<TextAsset>("NativeLeague").text);
            if(Seed.rows.Length!=60||Seed.champions.Select(c=>c.name).Distinct().Count()!=116)throw new InvalidDataException("League catalog incomplete");
            dir=folder??Path.Combine(Application.persistentDataPath,"Careers");Directory.CreateDirectory(dir);
        }
        public static int Hash(string s){unchecked{uint h=2166136261;foreach(char c in s){h^=c;h*=16777619;}return (int)(h&0x7fffffff);}}
        public int Roll(int min,int max){unchecked{uint x=Data.rng;if(x==0)x=928381;x^=x<<13;x^=x>>17;x^=x<<5;Data.rng=x;return min+(int)(x%(uint)(max-min+1));}}
        string PathFor(int slot)=>Path.Combine(dir,"career-"+slot+".json");
        public string ExportPath=>Path.Combine(dir,"export-"+Slot+".json");
        public bool Exists(int slot)=>File.Exists(PathFor(slot))||File.Exists(PathFor(slot)+".bak");
        public NativeSave Read(int slot)=>Read(slot,out _);
        NativeSave Read(int slot,out string original)
        {
            original=null;
            foreach(var path in new[]{PathFor(slot),PathFor(slot)+".bak"})try
            {
                if(!File.Exists(path))continue;
                string json=File.ReadAllText(path);
                var d=JsonUtility.FromJson<NativeSave>(json);
                if(d!=null&&d.version==1&&d.club>=0&&d.club<d.teams.Count&&d.players.Count>0&&d.teams.Count>=60)
                {
                    original=json;return d;
                }
            }catch(Exception e){Debug.LogWarning(e.Message);}
            return null;
        }
        public bool Load(int slot)
        {
            var d=Read(slot,out string original);if(d==null)return false;
            if(d.financeRulesVersion<2)
            {
                string backup=PathFor(slot)+".before-finance-v2";
                if(!File.Exists(backup))
                {
                    string temporary=backup+".tmp";
                    File.WriteAllText(temporary,original);
                    File.Move(temporary,backup);
                }
            }
            Data=d;Slot=slot;
            bool changed=SeedLocalFreeAgents();
            if(MigrateFinances()||changed)Save();
            return true;
        }
        public void Save()
        {
            if(Data==null||Slot<1||Slot>5)return;
            Data.serial++;
            string path=PathFor(Slot),temp=path+".tmp",bak=path+".bak";
            File.WriteAllText(temp,JsonUtility.ToJson(Data));
            if(File.Exists(path))
            {
                if(File.Exists(bak))File.Delete(bak);
                File.Move(path,bak);
            }
            File.Move(temp,path);
        }
        public void Copy(int slot){if(slot<1||slot>5||Exists(slot))throw new InvalidOperationException("Choose an empty slot");Slot=slot;Save();}
        public void Export(){Save();File.Copy(PathFor(Slot),ExportPath,true);}
        public void Erase(int slot){foreach(string p in new[]{PathFor(slot),PathFor(slot)+".bak",PathFor(slot)+".tmp",PathFor(slot)+".before-finance-v2",PathFor(slot)+".before-finance-v2.tmp"})if(File.Exists(p))File.Delete(p);if(Slot==slot){Data=null;Slot=0;}}
        public bool ImportNative(string path,int slot)
        {
            if(slot<1||slot>5||Exists(slot)||!File.Exists(path))return false;
            var incoming=JsonUtility.FromJson<NativeSave>(File.ReadAllText(path));
            if(incoming==null||incoming.version!=1||incoming.teams==null||incoming.teams.Count<60||incoming.club<0||incoming.club>=incoming.teams.Count||incoming.players.Count<300)return false;
            Data=incoming;Slot=slot;SeedLocalFreeAgents();MigrateFinances();Save();return true;
        }
        public void Fresh(int slot,int index,string customName=null,string customTag=null,string region=null)
        {
            if(slot<1||slot>5||Exists(slot))throw new InvalidOperationException("Choose an empty career slot");
            bool custom=index==Seed.rows.Length;
            if(index<0||index>Seed.rows.Length)throw new ArgumentException("Club");
            if(custom&&(string.IsNullOrWhiteSpace(customName)||customName.Length>28||string.IsNullOrEmpty(customTag)||customTag.Length<2||customTag.Length>4||!customTag.All(c=>c>='A'&&c<='Z'||c>='0'&&c<='9')||!Regions.Contains(region)||Seed.rows.Any(c=>c.tag==customTag||string.Equals(c.name,customName,StringComparison.OrdinalIgnoreCase))))throw new ArgumentException("Choose a unique club name, 2–4 character tag and region");
            Slot=slot;Data=new NativeSave{club=index,financeRulesVersion=2,cash=custom?420000:560000+Math.Max(0,Seed.rows[index].@base-70)*23000,rng=(uint)Hash(Guid.NewGuid().ToString())};
            Data.clubEventSeed=(int)Data.rng|1;
            foreach(var row in Seed.rows)
            {
                var t=new NativeClub{name=row.name,tag=row.tag,region=row.region};
                int team=Data.teams.Count;
                for(int role=0;role<5;role++){string n=row.roster[role];int b=n.StartsWith("Vacant")?63:row.@base;if(new[]{"Chovy","Faker","Keria","Ruler","Bin","Knight","Zeus","Caps","Viper","Canyon","Gumayusi"}.Contains(n))b+=4;t.roster[role]=Add(n,role,b,Roll(20,27),team);}
                Data.teams.Add(t);
            }
            if(custom)Data.teams.Add(new NativeClub{name=customName,tag=customTag,region=region});
            string[] old={"Flandre","Pyosik","APA","Zven","Ghost","Trymbi","Oscarinin","Juhan","Humanoid","Crownshot","Hang","SofM","Rekkles","Perkz","Odoamne","Jankos","Doublelift"};
            int[] roles={0,1,2,3,3,4,0,1,2,3,4,1,4,2,0,1,3};
            for(int i=0;i<old.Length;i++)if(!Data.players.Any(p=>p.name.Equals(old[i],StringComparison.OrdinalIgnoreCase)))Data.market.Add(Add(old[i],roles[i],Roll(72,85),Roll(24,30),-1));
            Market(20);SeedLocalFreeAgents();Schedule();OpenRecruitmentSeason(false);Save();
        }
        string Handle()
        {
            for(int i=0;i<1000;i++)
            {
                string n=Handles[Roll(0,Handles.Length-1)]+Ends[Roll(0,Ends.Length-1)]+(i<20?"":Roll(1,99).ToString());
                if(!Data.players.Any(p=>p.name.Equals(n,StringComparison.OrdinalIgnoreCase)))return n;
            }
            return "Prospect"+Data.players.Count;
        }
        int Add(string name,int role,int baseline,int age,int team)
        {
            var p=new NativePlayer{id=Data.players.Count,name=name,role=role,age=age,team=team,potential=Mathf.Clamp(baseline+Roll(4,22),65,99),trainer=Roll(0,2),salary=Math.Max(25000,baseline*baseline*45),years=Roll(1,3)};
            for(int i=0;i<14;i++)p.ratings[i]=Mathf.Clamp(baseline+Roll(-8,8),35,99);
            p.potential=Math.Max(p.potential,p.Overall);
            int err=Hash(p.id+":"+p.name)%100;int estimate=p.potential+(err>=95?5:err>=90?-5:err>=80?3:err>=70?-3:0);
            p.projection=estimate>=91?3:estimate>=86?2:estimate>=80?1:0;
            var pool=Seed.champions.Where(c=>c.role==role).ToArray();
            string[] stars={"Faker:Zed","Chovy:Ahri","Bin:Jax","Canyon:Nidalee","Ruler:Vayne","Caps:Orianna","Keria:Thresh","Zeus:Jayce","Gumayusi:Varus","Oner:Lee Sin","Viper:Caitlyn","Kiin:Renekton"};
            string signature=stars.FirstOrDefault(x=>x.StartsWith(name+":",StringComparison.Ordinal));
            p.champion=signature!=null?signature.Split(':')[1]:pool[Roll(0,pool.Length-1)].name;
            Data.players.Add(p);return p.id;
        }
        void Market(int count){for(int i=0;i<count;i++)Data.market.Add(Add(Handle(),i%5,Roll(65,86),Roll(20,29),-1));}
        public void Rename(int id,string name){Guard();if(string.IsNullOrWhiteSpace(name)||name.Length>16||Data.players.Any(p=>p.id!=id&&p.name.Equals(name,StringComparison.OrdinalIgnoreCase)))throw new ArgumentException("Use a unique nickname of 1–16 characters");Data.players[id].name=name.Trim();Save();}
        void Guard(){if(Busy)throw new InvalidOperationException("Complete or reset the draft or match first");}
        public int StaffLevel(int role)=>Data.staff.FirstOrDefault(s=>s.role==role)?.rank+1??0;
        public int[] StaffRatings(NativeStaff staff)=>staff.attributes?.Length==5?staff.attributes:Offer(staff.role,staff.rank,staff.profile).attributes;
        public int Benefit(int role)
        {
            var staff=Data.staff.FirstOrDefault(x=>x.role==role);
            if(staff==null)return 0;
            var v=StaffRatings(staff);
            float rating=role==7?v[0]*.15f+v[1]*.30f+v[2]*.08f+v[3]*.32f+v[4]*.15f:
                v[0]*.34f+v[1]*.25f+v[2]*.18f+v[3]*.13f+v[4]*.10f;
            float payGrade=staff.rank==0?1:staff.rank==1?1.13f:1.28f;
            return Math.Max(1,Mathf.RoundToInt(Perks[role,1]*.83f*payGrade*rating/73f*(staff.profile==0?1.12f:.91f)));
        }
        int Discount(int amount)=>Mathf.RoundToInt(amount*(1-.01f*Benefit(5)));
        public NativeStaff Offer(int role,int rank,int candidate=0)
        {
            if(role<0||role>=StaffRoles.Length||rank<0||rank>2||candidate<0||candidate>2)throw new ArgumentOutOfRangeException();
            int offset=Data.club*5+(Data.year-2026)*7,k=role*13+rank*3+candidate,wage=Wages[role]*(1<<rank);
            var rng=new System.Random(Hash("staff/"+Data.club+"/"+Data.year+"/"+k));
            var stats=Enumerable.Range(0,5).Select(i=>Mathf.Clamp(63+rank*4+rng.Next(-18,20)+(i==candidate?11:0),35,97)).ToArray();
            string name=role==6&&candidate==0?new[]{"Nori the Fox","Pepper the Lynx","Bibi the Ray"}[rank]:
                First[(k+offset)%24]+" "+Last[(k*7+offset*3+Data.year-2026)%24];
            return new NativeStaff{role=role,rank=rank,profile=candidate,attributes=stats,wage=wage,fee=wage*(4+rank)*(role==3?2:1),name=name};
        }
        public void Hire(int role,int rank,int candidate=0){Guard();var o=Offer(role,rank,candidate);Pay(o.fee);Data.staff.RemoveAll(s=>s.role==role);Data.staff.Add(o);Save();}
        public bool NewYouthNotice=>Data?.latestYouth!=null&&Data.latestYouth.Count>0&&
            Data.seenYouthBatch!=Data.latestYouth[0]+1;
        public void SeeYouthNotice(){if(!NewYouthNotice)return;Data.seenYouthBatch=Data.latestYouth[0]+1;Save();}
        int ActivityStamp=>Data.year*1000+Data.week+1;
        public bool CanTeamBuild=>!Busy&&Ready&&Data.stage!="Offseason"&&Data.teamActivityStamp!=ActivityStamp;
        public int CurrentTeamActivity=>Data.teamActivityStamp==ActivityStamp?Data.teamActivity:0;
        public void TeamBuild(int activity)
        {
            if(activity<0||activity>=TeamActivities.Length)throw new ArgumentOutOfRangeException(nameof(activity));
            if(!CanTeamBuild)throw new InvalidOperationException("One team activity per active week, before draft");
            Pay(TeamActivityCosts[activity]);
            Data.cohesion=Math.Min(60,Data.cohesion+4*(activity+1));
            Data.teamActivity=activity+1;Data.teamActivityStamp=ActivityStamp;Save();
        }
        public void SetPractice(int plan){Guard();if(plan<0||plan>=PracticePlans.Length)throw new ArgumentOutOfRangeException(nameof(plan));Data.practice=plan;Save();}
        public void Dismiss(int role){Guard();Data.staff.RemoveAll(s=>s.role==role);Save();}
        public void Scout(int role){Guard();if(Data.scouted>=Benefit(3))throw new InvalidOperationException("No scouting reports remaining");if(YouthIntakeUsed>=YouthIntakeCap)throw new InvalidOperationException("The four-prospect intake is full this season");RecordYouthIntake(1);int i=Add(Handle(),role,Roll(65,79)+StaffLevel(3),Roll(17,19),-1);Data.scouted++;Data.players[i].academyScouted=true;Data.youth.Add(i);Data.scoutedIds.Add(i);Save();}
        void Pay(int n){if(Data.cash<n)throw new InvalidOperationException("Insufficient funds");Data.cash-=n;}
        public int WeeklyPayroll=>Contracted.Sum(i=>Data.players[i].salary)/52+Data.staff.Sum(s=>s.wage);
        public int WeeklyOverhead=>12000-Data.staff.Where(s=>s.profile==2).Sum(s=>Mathf.RoundToInt(s.wage*StaffRatings(s)[4]/260f));
        public int WeeklyCosts=>WeeklyPayroll+Math.Max(4500,WeeklyOverhead);
        public bool IsExpansionClub=>Data.club>=Seed.rows.Length;
        public int WeeklyLeagueShare=>34500+(IsExpansionClub?11000:Math.Max(0,Seed.rows[Data.club].@base-70)*210);
        public int WeeklyExpansionSupport=>!IsExpansionClub?0:Data.year==2026?5000:Data.year==2027?2500:0;
        public int WeeklyBaseIncome=>WeeklyLeagueShare+WeeklyExpansionSupport+WeeklyEarnedSponsorship+Benefit(4)/2;
        int MatchIncome(bool won)=> (won?13000:4000)+Mathf.RoundToInt(Benefit(7)*.38f*(won?1.25f:1)*(1+.05f*StaffLevel(6)));
        public int ProjectedWeeklyNet=>WeeklyBaseIncome+(Opponent>=0?MatchIncome(false):0)-WeeklyCosts;
        public int CashRunwayWeeks=>ProjectedWeeklyNet<0?Math.Max(0,Data.cash)/-ProjectedWeeklyNet:int.MaxValue;
        // A historical record is derived from existing saves, not a feature flag
        // players have to play another season to earn. Cache between fixtures.
        List<NativeHistory> archivedMatches;
        int archivedCount=-1,archivedYear,archivedClub;
        (int wins,int losses)[] archivedRecords;
        (int wins,int losses)[] RecentCompletedRecords()
        {
            if(archivedMatches!=Data.history||archivedCount!=Data.history.Count||
                archivedYear!=Data.year||archivedClub!=Data.club)
            {
                archivedMatches=Data.history;archivedCount=Data.history.Count;
                archivedYear=Data.year;archivedClub=Data.club;
                archivedRecords=Data.history.Where(m=>m.year>=Data.year-4&&m.year<Data.year&&
                    m.stage=="Regional"&&(m.a==Data.club||m.b==Data.club))
                    .GroupBy(m=>m.year).OrderByDescending(g=>g.Key).Select(g=>
                    {
                        int wins=g.Count(m=>m.winner==Data.club);
                        return (wins:wins,losses:g.Count()-wins);
                    }).Where(r=>r.wins+r.losses>=8).ToArray();
            }
            return archivedRecords;
        }
        public int ProvenClubReputation
        {
            get
            {
                var history=RecentCompletedRecords();
                return history.Length*2+history.Take(3).Sum(r=>r.wins>r.losses?4+(r.wins-r.losses>=5?1:0):0);
            }
        }
        public int WeeklyEarnedSponsorship
        {
            get
            {
                var history=RecentCompletedRecords().Take(3).ToArray();
                return history.Length*1900+history.Count(r=>r.wins>r.losses)*5200;
            }
        }
        bool MigrateFinances()
        {
            if(Data.financeRulesVersion>=2)return false;
            if(Data.financeRulesVersion<1&&IsExpansionClub&&Data.year<=2027&&Data.cash<2*WeeklyCosts)
            {
                int missed=Data.history.Count(x=>x.a==Data.club||x.b==Data.club);
                if(missed>0)
                {
                    int catchUp=Math.Min(180000,Math.Min(6,missed)*(WeeklyLeagueShare+WeeklyExpansionSupport-21000));
                    Data.expansionTransitionGrant=Math.Min(catchUp,2*WeeklyCosts-Data.cash);
                    Data.cash+=Data.expansionTransitionGrant;
                }
            }
            // Settle a bounded portion of sponsorship that established careers
            // could not receive under the previous rules. Only cash-strapped clubs
            // with a proven winning record and sustainable payroll qualify.
            var winning=RecentCompletedRecords().Take(3).Where(r=>r.wins>r.losses).Take(2).ToArray();
            if(winning.Length>0&&WeeklyCosts<=WeeklyBaseIncome+7000)
            {
                int accrued=Math.Min(230000,winning.Sum(r=>r.wins*10000+(r.wins+r.losses)*2000));
                Data.historicalSponsorSettlement=(int)Math.Min(accrued,Math.Max(0L,4L*WeeklyCosts-Data.cash));
                Data.cash+=Data.historicalSponsorSettlement;
            }
            Data.financeRulesVersion=2;
            return true;
        }
        public int SigningFee(NativePlayer p)=>Discount(p.salary/5);
        public void Promote(int id){Guard();if(!Club.bench.Contains(id))throw new InvalidOperationException("Not a reserve");var p=Data.players[id];int old=Club.roster[p.role];Club.bench.Remove(id);if(old>=0)Club.bench.Add(old);Club.roster[p.role]=id;Save();}
        public void Release(int id){Guard();if(!Club.bench.Contains(id))throw new InvalidOperationException("Move the player to the bench first");var p=Data.players[id];Pay(p.salary*p.years/3);p.team=-1;p.transferListed=false;Club.bench.Remove(id);Data.market.Add(id);Save();}

        public int Focus(NativePlayer p)
        {
            if(p.focus>=0&&p.focus<14&&p.ratings[p.focus]<p.potential)return p.focus;
            int best=-1;float gain=0;for(int i=0;i<14;i++){float g=(p.potential-p.ratings[i])*(i<8?1:1.35f);if(g>gain){gain=g;best=i;}}return best;
        }
        public void SetFocus(int id,int focus){Data.players[id].focus=focus;Save();}
        public void AutoAll(){foreach(int i in Contracted)Data.players[i].focus=-1;Save();}
        void Train()
        {
            Data.lastTraining.Clear();
            foreach(int i in Contracted){var p=Data.players[i];int k=Focus(p);if(k<0)continue;int chance=new[]{58,32,13}[p.trainer];if(p.age>28)chance/=2;chance+=Benefit(1)+Math.Min(12,Data.staff.Where(x=>x.profile==1).Sum(x=>StaffRatings(x)[1])/65);if(Data.practice==4)chance+=Club.bench.Contains(i)?20:5;if(Roll(0,99)<chance){p.ratings[k]=Math.Min(p.potential,p.ratings[k]+(p.trainer==0&&Roll(0,99)<25?2:1));Data.lastTraining.Add(p.name+" + "+Seed.roles[p.role].names[k]+" · "+p.ratings[k]);}if(p.ratings[k]>=p.potential)p.focus=-1;}
        }
        void Schedule()
        {
            Data.schedule.Clear();Data.playoff.Clear();Data.stage="Regional";Data.week=0;
            foreach(var t in Data.teams){t.wins=t.losses=0;}
            foreach(string region in Regions)
            {
                var ids=Enumerable.Range(0,Data.teams.Count).Where(i=>Data.teams[i].region==region).ToList();
                if(ids.Count%2!=0)ids.Add(-1);int count=ids.Count;
                for(int round=0;round<count-1;round++)
                {
                    for(int leg=0;leg<2;leg++)
                    {
                        int w=round+leg*(count-1);while(Data.schedule.Count<=w)Data.schedule.Add(new NativeWeek());
                        for(int i=0;i<count/2;i++){int a=ids[i],b=ids[count-1-i];if(a>=0&&b>=0)Data.schedule[w].games.Add(leg==0?new NativeFixture(a,b):new NativeFixture(b,a));}
                    }
                    int tail=ids[count-1];ids.RemoveAt(count-1);ids.Insert(1,tail);
                }
            }
        }
        public List<NativeFixture> Fixtures=>Data.stage=="World playoffs"?Data.playoff:Data.stage=="Regional"&&Data.week<Data.schedule.Count?Data.schedule[Data.week].games:new List<NativeFixture>();
        public int Opponent {get{foreach(var g in Fixtures){if(g.a==Data.club)return g.b;if(g.b==Data.club)return g.a;}return -1;}}
        public IEnumerable<int> Standings(string region)=>Enumerable.Range(0,Data.teams.Count).Where(i=>region=="All"||Data.teams[i].region==region).OrderByDescending(i=>Data.teams[i].Rate).ThenBy(i=>i);
        public int ActivePlan=>Data.opponentPlans.FirstOrDefault(p=>p.opponent==Opponent)?.plan??Data.plan;
        public int EnemyPlan=>Opponent<0?0:Hash(Data.year+"/"+Data.week+"/"+Opponent+"/91")%7;
        public void SetPlan(int plan,bool opponent){Guard();if(opponent&&Opponent>=0){Data.opponentPlans.RemoveAll(p=>p.opponent==Opponent);Data.opponentPlans.Add(new NativePlan{opponent=Opponent,plan=plan});}else Data.plan=plan;Save();}
        public NativePlayer[] Lineup(int team,bool staff=false)
        {
            var result=Data.teams[team].roster.Select(i=>i>=0?Data.players[i]:null).ToArray();
            if(result.Any(p=>p==null))throw new InvalidOperationException("Fill all five roles first");
            if(staff)for(int i=0;i<5;i++){var p=JsonUtility.FromJson<NativePlayer>(JsonUtility.ToJson(result[i]));p.ratings[1]=Math.Min(99,p.ratings[1]+Benefit(0));p.ratings[2]=Math.Min(99,p.ratings[2]+Benefit(0));p.ratings[7]=Math.Min(99,p.ratings[7]+Benefit(6));if(i==1)p.ratings[11]=Math.Min(99,p.ratings[11]+Benefit(2));if(i==4)p.ratings[8]=Math.Min(99,p.ratings[8]+Benefit(2));int penalty=ConditionPenalty(p);if(penalty>0)for(int k=0;k<p.ratings.Length;k++)p.ratings[k]=Math.Max(1,p.ratings[k]-penalty);result[i]=p;}
            return result;
        }
        public NativeDraft Draft(){if(!Ready||Opponent<0)throw new InvalidOperationException("No playable fixture");return new NativeDraft(this,Lineup(Data.club,true),Lineup(Opponent),ActivePlan,EnemyPlan);}
        public void ResetDraft(){if(!string.IsNullOrEmpty(Data.pending))throw new InvalidOperationException("Finish pending match");Data.draft.Clear();Save();}
        public string Prepare()
        {
            if(!string.IsNullOrEmpty(Data.pending))return Data.pending;
            var draft=Draft();draft.Finish();
            var packet=NativeSimulation.Play(this,Data.club,Opponent,ActivePlan,EnemyPlan,draft.Picks,Hash(Data.year+"/"+Data.week+"/"+Data.club+"/"+Opponent));
            Data.pending=JsonUtility.ToJson(packet);Data.draft.Clear();Save();return Data.pending;
        }
        public string CoachMatch(int minute,int call)
        {
            if(string.IsNullOrEmpty(Data.pending)||call<1||call>CoachingCalls.Length)
                throw new InvalidOperationException("No valid coaching call");
            var old=MatchPacket.Parse(Data.pending);
            bool first=minute==CoachingMinutes[0];
            if(!(first?old.coachFirst==0&&old.coachSecond==0:minute==CoachingMinutes[1]&&old.coachFirst!=0&&old.coachSecond==0))
                throw new InvalidOperationException("This coaching window is closed");
            var picks=new[]{old.frames[0].players.Take(5).Select(x=>x.champion).ToArray(),
                old.frames[0].players.Skip(5).Select(x=>x.champion).ToArray()};
            var packet=NativeSimulation.Play(this,Data.club,Opponent,ActivePlan,EnemyPlan,picks,
                Hash(Data.year+"/"+Data.week+"/"+Data.club+"/"+Opponent),first?call:old.coachFirst,first?0:call,old.objectiveSteals);
            // Old already-started fixtures retain their original outcome following an upgrade.
            if(old.coachingVersion!=1)throw new InvalidOperationException("Finish this older fixture first");
            Data.pending=JsonUtility.ToJson(packet);Save();return Data.pending;
        }
        void Record(int a,int b,MatchPacket packet)
        {
            int win=packet.winner==0?a:b,lose=win==a?b:a;
            if(Data.stage=="Regional"){Data.teams[win].wins++;Data.teams[lose].losses++;}
            var last=packet.frames[packet.frames.Length-1];
            foreach(var q in last.players){var p=Data.players[q.id];p.games++;p.kills+=q.kills;p.deaths+=q.deaths;p.assists+=q.assists;p.cs+=q.cs;p.wards+=q.wards;p.damage+=q.damage;p.gold+=q.gold;
                p.seasonGames++;p.seasonKills+=q.kills;p.seasonDeaths+=q.deaths;p.seasonAssists+=q.assists;
                p.seasonCs+=q.cs;p.seasonWards+=q.wards;p.seasonDamage+=q.damage;
                if(packet.laneStats&&(q.role==3||q.role==4))
                {
                    p.seasonLaneSamples++;
                    var adc=q.role==3?q:last.players[Array.IndexOf(last.players,q)-1];
                    p.seasonAdcLaneDeaths+=adc.laneDeaths;
                    p.seasonLaneResponsibility+=q.role==3?adc.lanePositioning:adc.laneCover;
                }}
            Data.history.Insert(0,new NativeHistory{year=Data.year,week=Data.week,stage=Data.stage,a=a,b=b,winner=win,minutes=last.time/60,laneStats=packet.laneStats,kills=last.kills,gold=last.gold,players=last.players});
            if(a==Data.club||b==Data.club)Data.financeMatchIncome+=MatchIncome(win==Data.club);
        }
        public void Advance()
        {
            if(!Ready||Data.stage=="Offseason")throw new InvalidOperationException("Fill your lineup or start the new season");
            int opp=Opponent;MatchPacket pending=opp<0?null:MatchPacket.Parse(Prepare());
            Data.financeMatchIncome=0;
            var winners=new List<int>();
            foreach(var g in Fixtures)
            {
                int a=g.a,b=g.b;
                MatchPacket p;
                if(a==Data.club||b==Data.club){a=Data.club;b=opp;p=pending;}
                else p=NativeSimulation.Play(this,a,b,Hash(a+"/"+Data.week)%7,Hash(b+"/"+Data.week)%7,null,Hash(Data.year+"/"+Data.week+"/"+a+"/"+b));
                Record(a,b,p);winners.Add(p.winner==0?a:b);
            }
            Data.pending=null;Data.draft.Clear();Train();ProgressClubConditions();
            Data.financeIncome=WeeklyBaseIncome+Data.financeMatchIncome;
            int costs=WeeklyCosts,surplus=Data.financeIncome-costs;
            int payback=Math.Min(Data.boardDebt,Math.Min(7000,Math.Max(0,Math.Min(surplus/4,Data.cash+surplus-2*costs))));
            Data.financeDebtPayment=payback;
            Data.boardDebt-=payback;Data.financeCosts=costs+payback;
            Data.cash+=Data.financeIncome-Data.financeCosts;
            if(Data.cash<0&&Data.boardAdvanceYear!=Data.year)
            {
                Data.cash+=150000;Data.boardDebt+=165000;Data.boardAdvanceYear=Data.year;
            }
            Data.cohesion=Math.Max(0,Data.cohesion-3);Data.week++;RecruitmentWeek();DevelopAcademyExports();ClubMarketWeek();ReviewAcademyMarket();
            if(Data.stage=="Regional"&&Data.week>=Data.schedule.Count)
            {
                var ids=Regions.SelectMany(r=>Standings(r).Take(2)).ToList();
                ids.AddRange(Regions.Select(r=>Standings(r).Skip(2).First()).OrderByDescending(i=>Data.teams[i].Rate).Take(4));
                Data.stage="World playoffs";Bracket(ids);
            }
            else if(Data.stage=="World playoffs")
            {
                if(winners.Count==1){Data.champions.Add(new NativeChampion{year=Data.year,team=winners[0]});if(winners[0]==Data.club)Data.cash+=250000;Data.stage="Offseason";Data.playoff.Clear();}
                else Bracket(winners);
            }
            CheckMidSplitRetirements();OpenClubEvent();Save();
        }
        void Bracket(List<int> ids){Data.playoff.Clear();for(int i=0;i<ids.Count/2;i++)Data.playoff.Add(new NativeFixture(ids[i],ids[ids.Count-1-i]));}
        static float PerGame(int n,NativePlayer p)=>n/(float)Math.Max(1,p.seasonGames);
        static float SeasonImpact(NativePlayer p)
        {
            float k=PerGame(p.seasonKills,p),d=PerGame(p.seasonDeaths,p),a=PerGame(p.seasonAssists,p);
            float farm=PerGame(p.seasonCs,p)/100f,vision=PerGame(p.seasonWards,p)/10f,damage=PerGame(p.seasonDamage,p)/10000f;
            float ownLaneErrors=p.seasonLaneResponsibility/(float)Math.Max(1,p.seasonLaneSamples);
            if(p.role==4)return .42f*a+.90f*vision+.25f*damage-.34f*d-.69f*ownLaneErrors;
            if(p.role==1)return .37f*k+.35f*a+.52f*vision+.52f*farm+.25f*damage-.34f*d;
            if(p.role==3)return .52f*k+.23f*a+.68f*farm+.80f*damage-.41f*d-.55f*ownLaneErrors;
            return .43f*k+.25f*a+.65f*farm+.59f*damage-.38f*d;
        }
        void ReviewBreakoutSeason()
        {
            Data.lastBreakouts=new List<string>();
            foreach(var group in Data.players.Where(p=>p.seasonGames>=8).GroupBy(p=>p.role))
            {
                var peers=group.Select(p=>new{player=p,impact=SeasonImpact(p)}).OrderByDescending(x=>x.impact).ToArray();
                if(peers.Length<8)continue;
                float average=peers.Average(x=>x.impact);
                for(int rank=0;rank<peers.Length;rank++)
                {
                    var p=peers[rank].player;
                    float percentile=1-rank/(float)(peers.Length-1),rating=Mathf.Clamp01((p.Overall-57)/40f);
                    if(percentile<.70f||percentile<rating+.10f||peers[rank].impact<average*1.12f)continue;
                    int gain=(percentile>=.93f?4:percentile>=.83f?3:2)-(p.age>=27?1:0);
                    gain=Math.Min(gain,99-p.potential);if(gain<=0)continue;
                    p.potential+=gain;
                    int firstProjection=p.projection;
                    int projected=p.potential+Hash(p.id+"/projection/"+Data.year)%7-3;
                    p.projection=Math.Max(firstProjection,projected>=92?3:projected>=85?2:projected>=77?1:0);
                    if(p.team==Data.club)Data.lastBreakouts.Add(p.name+" · breakout season · "+p.Report);
                }
            }
            foreach(var p in Data.players)
                p.seasonGames=p.seasonKills=p.seasonDeaths=p.seasonAssists=p.seasonCs=p.seasonWards=p.seasonDamage=p.seasonAdcLaneDeaths=p.seasonLaneSamples=p.seasonLaneResponsibility=0;
        }
        public void NextSeason()
        {
            if(Data.stage!="Offseason")return;ReviewBreakoutSeason();Data.year++;
            foreach(var p in Data.players.Where(p=>p.team>=0)){p.age++;p.years--;if(p.team!=Data.club&&p.years<=0)p.years=1;if(p.age>29&&Roll(0,99)<35){int k=Roll(0,7);p.ratings[k]=Math.Max(35,p.ratings[k]-1);}}
            foreach(int id in Data.market)Data.players[id].age++;
            ProcessRetirements();
            ReleaseExpiredContracts();
            Data.clubEvent=null;foreach(var p in Data.players){p.fatigueWeeks=0;p.injuryWeeks=0;}Data.cash+=110000;Market(10);Data.scouted=0;foreach(int i in Data.scoutedIds)Data.players[i].academyScouted=true;Data.scoutedIds.Clear();Schedule();OpenRecruitmentSeason(true);ClubMarketOffseason();Save();
        }
    }
    public sealed class NativeDraft
    {
        static readonly int[] Order={0,1,0,1,0,1,0,1,1,0,0,1,1,0,1,0,1,0,0,1},Priority={0,3,1,2,4};
        static readonly int[,] Bias={{2,2,2,2,2,2,2,2},{2,5,3,5,1,4,0,0},{2,0,1,0,3,2,6,4},{4,3,0,1,6,2,1,3},{1,3,7,3,1,2,2,1},{5,0,0,0,2,1,7,6},{2,2,1,6,5,5,1,1}};
        readonly NativeCareer c;readonly NativePlayer[][] teams;readonly int[] plans;readonly HashSet<string> used=new HashSet<string>();readonly int first;
        public readonly string[][] Picks={new string[5],new string[5]};public readonly List<NativeDraftMove> Moves=new List<NativeDraftMove>();
        public bool Complete=>Moves.Count>=20;
        public bool Ban=>Moves.Count<6||Moves.Count>=12&&Moves.Count<16;
        public int Side=>Complete?-1:Order[Moves.Count]^first;
        public NativeDraft(NativeCareer career,NativePlayer[] a,NativePlayer[] b,int pa,int pb)
        {
            c=career;teams=new[]{a,b};plans=new[]{pa,pb};first=c.Fixtures.Any(g=>g.b==c.Data.club)?1:0;
            foreach(var m in c.Data.draft)if(!Lock(m.role,m.champion,false))throw new InvalidDataException("Invalid saved draft");
        }
        public IEnumerable<ChampionSeed> Options(int role)=>c.Seed.champions.Where(x=>x.role==role&&!used.Contains(x.name)&&(Ban||string.IsNullOrEmpty(Picks[Side][role])));
        public bool Lock(int role,string champion,bool save=true)
        {
            if(Complete||role<0||role>4||!Options(role).Any(x=>x.name==champion))return false;
            int who=Side;bool ban=Ban;if(!ban)Picks[who][role]=champion;
            used.Add(champion);Moves.Add(new NativeDraftMove{side=who,role=role,champion=champion,ban=ban});
            if(save){c.Data.draft=new List<NativeDraftMove>(Moves);c.Save();}return true;
        }
        public void Auto(bool save=true)
        {
            if(Complete)return;int who=Side;var rng=new System.Random(NativeCareer.Hash(c.Data.year+"/"+c.Data.week+"/"+c.Data.club+"/"+Moves.Count));
            ChampionSeed best=null;double score=-1e9;
            foreach(int role in Priority)
            {
                foreach(var op in Options(role))
                {
                    var p=teams[who][role];double q=rng.NextDouble()*7;
                    if(Ban)q+=(op.name==teams[1-who][role].champion?5:0)-(op.name==p.champion?4:0);
                    else q+=Bias[plans[who],op.style]+(op.name==p.champion?2:0)+(p.ratings[op.style]-75)*.1;
                    if(q>score){best=op;score=q;}
                }
                if(!Ban&&best!=null)break;
            }
            if(best==null||!Lock(best.role,best.name,save))throw new InvalidOperationException("Draft exhausted");
        }
        public void Finish(){while(!Complete)Auto(false);}
    }
}

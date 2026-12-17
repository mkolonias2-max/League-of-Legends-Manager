using System;
using System.Linq;

namespace LeagueManager
{
    [Serializable] public sealed class NativeClubEvent
    {
        public int kind,player=-1,year,week,choice=-1;
    }

    public sealed class ClubEventOption
    {
        public readonly string label;
        public readonly int cash,cohesion,recovery;
        public ClubEventOption(string label,int cash=0,int cohesion=0,int recovery=0)
        {this.label=label;this.cash=cash;this.cohesion=cohesion;this.recovery=recovery;}
    }

    public sealed partial class NativeCareer
    {
        public NativeClubEvent ClubEvent=>Data.clubEvent!=null&&Data.clubEvent.year==Data.year&&
            Data.clubEvent.week==Data.week&&Data.stage=="Regional"?Data.clubEvent:null;

        public string ClubEventTitle()
        {
            var e=ClubEvent;
            if(e==null)return "";
            switch(e.kind)
            {
                case 0:return "Sponsor shoot";
                case 1:return "Scrim retreat";
                case 2:return "Venue double-booked";
                case 3:return "Fan meet-up";
                case 4:return "Merch shipment error";
                case 5:return "Rookie disagreement";
                case 6:return Data.players[e.player].name+" is running on empty";
                default:return Data.players[e.player].name+" has a wrist strain";
            }
        }

        public string ClubEventDetail()
        {
            switch(ClubEvent?.kind)
            {
                case 0:return "A sponsor will pay for an evening shoot, but it cuts into the team's only free night.";
                case 1:return "A quiet practice venue is available. The team can also run drills at home.";
                case 2:return "Pay for a replacement practice room or ask the team to work remotely.";
                case 3:return "The fan club wants a public appearance. Selling tickets brings in cash; making it crew-only gives the squad a break.";
                case 4:return "The printer sent the wrong jerseys. Sell them as marked-down misprints or pay to redo the order.";
                case 5:return "Two players are clashing in scrims. A facilitator can help, or the captain can address it.";
                case 6:return "Fatigue reduces match ratings by 5 this week. Give them a lighter schedule or start a reserve.";
                case 7:return "A minor strain reduces match ratings by 10. It heals in two weeks, or in one with treatment.";
                default:return "";
            }
        }

        public ClubEventOption[] ClubEventOptions()
        {
            switch(ClubEvent?.kind)
            {
                case 0:return new[]{new ClubEventOption("Take the shoot",14000,-6),new ClubEventOption("Keep the night off",cohesion:4)};
                case 1:return new[]{new ClubEventOption("Book the retreat",-12000,14),new ClubEventOption("Run drills at home",cohesion:4)};
                case 2:return new[]{new ClubEventOption("Rent another room",-8000,3),new ClubEventOption("Practice remotely",cohesion:-7)};
                case 3:return new[]{new ClubEventOption("Sell tickets",8000,-4),new ClubEventOption("Team-only evening",cohesion:6)};
                case 4:return new[]{new ClubEventOption("Sell the misprints",6000,-3),new ClubEventOption("Reprint the order",-9000,5)};
                case 5:return new[]{new ClubEventOption("Hire a facilitator",-7000,10),new ClubEventOption("Let the captain handle it",cohesion:2)};
                case 6:return new[]{new ClubEventOption("Cancel extra scrims",cohesion:-3,recovery:1),new ClubEventOption("Keep the schedule")};
                case 7:return new[]{new ClubEventOption("Book treatment",-9500,recovery:2),new ClubEventOption("Recover at home")};
                default:return Array.Empty<ClubEventOption>();
            }
        }

        public string ClubEventOptionText(ClubEventOption o)
        {
            string cash=o.cash<0?" −$"+(-o.cash).ToString("N0"):o.cash>0?" +$"+o.cash.ToString("N0"):"";
            string mood=o.cohesion==0?"":(o.cohesion>0?" +":" ")+o.cohesion+" cohesion";
            string health=o.recovery==1?" · clears fatigue":o.recovery==2?" · 1 week quicker":"";
            return o.label+cash+mood+health;
        }

        public void ResolveClubEvent(int choice)
        {
            Guard();var e=ClubEvent;var options=ClubEventOptions();
            if(e==null||e.choice!=-1||choice<0||choice>=options.Length)throw new InvalidOperationException("That club event is closed");
            var o=options[choice];
            if(o.cash<0&&Data.cash<-o.cash)throw new InvalidOperationException("Not enough cash for this option");
            if(o.recovery!=0)
            {
                if(e.player<0||Data.players[e.player].team!=Data.club)throw new InvalidOperationException("That player has left your club");
                if(o.recovery==1)Data.players[e.player].fatigueWeeks=0;
                else Data.players[e.player].injuryWeeks=Math.Min(1,Data.players[e.player].injuryWeeks);
            }
            Data.cash+=o.cash;
            Data.cohesion=Math.Max(0,Math.Min(60,Data.cohesion+o.cohesion));
            e.choice=choice;Save();
        }

        public static string ConditionText(NativePlayer p)=>p.injuryWeeks>0?"Wrist strain · "+p.injuryWeeks+" wk":
            p.fatigueWeeks>0?"Tired · "+p.fatigueWeeks+" wk":"";
        public static int ConditionPenalty(NativePlayer p)=>p.injuryWeeks>0?10:p.fatigueWeeks>0?5:0;

        void ProgressClubConditions()
        {
            foreach(var p in Data.players.Where(p=>p.fatigueWeeks>0||p.injuryWeeks>0))
            {
                p.fatigueWeeks=Math.Max(0,p.fatigueWeeks-1);
                p.injuryWeeks=Math.Max(0,p.injuryWeeks-1);
            }
        }

        public RecruitQuote ExtensionOffer(int id,bool premium=false)
        {
            var p=Data.players[id];
            if(p.team!=Data.club||p.retired||p.years>=4||p.lastExtensionYear==Data.year)
                return new RecruitQuote{reason=p.lastExtensionYear==Data.year?"Already extended this season":"Contract cannot be extended"};
            bool starter=Club.roster[p.role]==id;
            int wage=p.salary+(premium?p.salary/4:0),fee=Discount(wage/10);
            int standing=Reputation-p.Overall;
            int valueTarget=Math.Max(45000,p.Overall*p.Overall*45);
            int relativeWage=(int)((long)wage*100/valueTarget)-100;
            int score=Math.Max(7,Math.Min(96,65+standing+(starter?13:-12)+Math.Max(-24,Math.Min(22,relativeWage))
                +(Data.cohesion-20)/5+(p.age>=28?6:0)));
            int draw=Hash(p.id+"/contract-extension/"+Data.club+"/"+Data.year)%100;
            return new RecruitQuote{wage=wage,fee=fee,willing=draw<score,affordable=Data.cash>=fee,
                reason=!starter?"Wants more playing time":standing< -8?"Wants a more competitive club":relativeWage<0?"Wants a higher salary":"Prefers to keep their options open"};
        }

        public bool Renew(int id,bool premium=false)
        {
            Guard();var p=Data.players[id];var q=ExtensionOffer(id,premium);
            if(q.wage<=0)throw new InvalidOperationException(q.reason);
            if(!q.willing){if(p.extensionRefusedYear!=Data.year){p.extensionRefusedYear=Data.year;Save();}return false;}
            Pay(q.fee);p.salary=q.wage;p.years++;p.lastExtensionYear=Data.year;p.extensionRefusedYear=0;Save();
            return true;
        }

        void ReleaseExpiredContracts()
        {
            Data.contractDepartures=new System.Collections.Generic.List<string>();
            foreach(int id in Contracted.Where(i=>Data.players[i].years<=0).ToArray())
            {
                var p=Data.players[id];bool starter=Club.roster[p.role]==id;
                if(starter)
                {
                    int sub=Club.bench.Where(i=>Data.players[i].role==p.role&&Data.players[i].years>0)
                        .OrderByDescending(i=>Data.players[i].Overall).DefaultIfEmpty(-1).First();
                    if(sub>=0)Club.bench.Remove(sub);
                    Club.roster[p.role]=sub;
                }
                else Club.bench.Remove(id);
                p.team=-1;p.years=0;p.transferListed=false;
                if(!Data.market.Contains(id))Data.market.Add(id);
                Data.contractDepartures.Add(p.name+" · "+Roles[p.role]+" · contract expired");
            }
        }

        public static int RetirementChance(int age)
        {
            if(age<24)return 0;
            int[] chances={1,2,4,7,12,19,28,39,51,63,73,81,88,93,97};
            return age>=24+chances.Length?100:chances[age-24];
        }

        void ProcessRetirements()
        {
            Data.clubRetirements=new System.Collections.Generic.List<string>();
            Data.leagueRetirements=new System.Collections.Generic.List<string>();
            var retirees=Data.players.Where(p=>!p.retired&&(p.team>=0||Data.market.Contains(p.id))&&
                Hash(p.id+"/retirement/"+Data.year)%100<RetirementChance(p.age)).OrderByDescending(p=>p.Overall).ThenBy(p=>p.id).ToArray();
            ApplyRetirements(retirees,false);
        }

        public static int MidSplitRetirementBasisPoints(int age)=>
            age<24?0:1+RetirementChance(age)/3;

        void CheckMidSplitRetirements()
        {
            if(Data.stage!="Regional"||Data.week<=0||Data.week>=Data.schedule.Count)return;
            var retirees=Data.players.Where(p=>!p.retired&&p.team>=0&&p.age>=24&&
                Hash(p.id+"/in-season-retirement/"+Data.year+"/"+Data.week)%10000<MidSplitRetirementBasisPoints(p.age))
                .GroupBy(p=>p.team).Select(team=>team.OrderByDescending(p=>p.age).ThenBy(p=>p.id).First()).ToArray();
            ApplyRetirements(retirees,true);
        }

        void ApplyRetirements(NativePlayer[] retirees,bool midSplit)
        {
            if(retirees.Length==0)return;
            if(Data.clubRetirements==null)Data.clubRetirements=new System.Collections.Generic.List<string>();
            if(Data.leagueRetirements==null)Data.leagueRetirements=new System.Collections.Generic.List<string>();
            var ownVacancies=new bool[5];
            var affected=new System.Collections.Generic.HashSet<int>();
            foreach(var p in retirees)
            {
                if(p.team>=0)
                {
                    int team=p.team;affected.Add(team);var t=Data.teams[team];bool starter=t.roster[p.role]==p.id;
                    if(starter)t.roster[p.role]=-1;else t.bench.Remove(p.id);
                    string announcement=p.name+" · "+Roles[p.role]+" · retired at "+p.age+(midSplit?" · W"+(Data.week+1):" · Offseason");
                    if(team==Data.club){Data.clubRetirements.Insert(0,announcement);if(starter)ownVacancies[p.role]=true;}
                    else Data.leagueRetirements.Insert(0,t.tag+" · "+announcement);
                }
                Data.market.Remove(p.id);p.team=-1;p.years=0;p.transferListed=false;p.retired=true;
            }
            if(Data.leagueRetirements.Count>12)Data.leagueRetirements.RemoveRange(12,Data.leagueRetirements.Count-12);
            foreach(int team in affected.OrderBy(t=>t))
            {
                var t=Data.teams[team];
                for(int role=0;role<5;role++)
                {
                    if(t.roster[role]>=0)continue;
                    // Do not fill the player's pre-existing vacancies or bypass their transfer decisions.
                    if(team==Data.club&&!ownVacancies[role])continue;
                    int r=role;
                    int sub=t.bench.Where(id=>Data.players[id].role==r).OrderByDescending(id=>Data.players[id].Overall).DefaultIfEmpty(-1).First();
                    if(sub>=0){t.bench.Remove(sub);t.roster[role]=sub;continue;}
                    // AI clubs fill holes through free agency, or field an academy graduate if no affordable pro fits.
                    if(team==Data.club)continue;
                    int buyer=team,level=ClubPull(team);
                    sub=Data.market.Where(id=>{var p=Data.players[id];return p.role==r&&!p.retired&&!p.regionalTrialist&&
                        p.Overall<=level+8&&ClubCanBuy(buyer,p.salary/6,p.salary);})
                        .OrderByDescending(id=>Data.players[id].Overall).DefaultIfEmpty(-1).First();
                    if(sub<0)sub=Add(Handle(),role,Math.Max(61,level-9),Roll(18,21),team);
                    else
                    {
                        var p=Data.players[sub];Data.market.Remove(sub);ApplyClubFunds(team,-p.salary/6);p.team=team;p.years=2;
                    }
                    t.roster[role]=sub;
                }
            }
        }

        void OpenClubEvent()
        {
            if(Data.stage!="Regional"||ClubEvent!=null||Data.week<=0||!Ready)return;
            if(Data.clubEventSeed==0)Data.clubEventSeed=(int)(Data.rng&0x7fffffffu)|1;
            var key=Club.tag+"/week-event/"+Data.year+"/"+Data.week+"/"+Data.clubEventSeed;
            int roll=Hash(key+"/draw")%100;
            int kind=roll<5?7:roll<25?6:Hash(key+"/story")%6;
            // Do not repeatedly give the same headlines or repeatedly strain one player.
            if(Data.clubEvent?.kind==kind)kind=(Hash(key+"/alternate")%5+kind+1)%6;
            var e=new NativeClubEvent{kind=kind,year=Data.year,week=Data.week};
            if(kind>=6)
            {
                var fit=Club.roster.Where(i=>i>=0&&ConditionPenalty(Data.players[i])==0).ToArray();
                if(fit.Length==0)e.kind=2;
                else
                {
                    e.player=fit[Hash(key+"/player")%fit.Length];
                    if(kind==6)Data.players[e.player].fatigueWeeks=1;
                    else Data.players[e.player].injuryWeeks=2;
                }
            }
            Data.clubEvent=e;
        }
    }
}

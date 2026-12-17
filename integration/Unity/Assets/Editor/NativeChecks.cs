using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;

namespace LeagueManager
{
    public static class NativeChecks
    {
        static void Check(bool v,string message){if(!v)throw new InvalidOperationException("Native career regression: "+message);}
        static void VerifyClubEventsAndRetirements(string dir)
        {
            var c=new NativeCareer(dir);c.Fresh(1,2);
            int subject=c.Club.roster[0];
            c.Club.tag=Enumerable.Range(0,300).Select(i=>"EV"+i).First(t=>NativeCareer.Hash(t+"/week-event/"+c.Data.year+"/1/"+c.Data.clubEventSeed+"/draw")%100<5);
            // Give the scenario's club young players so an unrelated rare roll cannot mask the event.
            foreach(int id in c.Contracted)c.Data.players[id].age=22;
            c.Advance();
            var e=c.ClubEvent;Check(e!=null&&e.kind==7&&c.Data.players[e.player].injuryWeeks==2,"weekly wrist strain generated automatically");
            var p=c.Data.players[e.player];int healthy=p.ratings[0];
            Check(c.Lineup(c.Data.club,true)[p.role].ratings[0]==healthy-10&&p.ratings[0]==healthy,"condition affects match ratings without changing permanent ability");
            var d=new NativeCareer(dir);Check(d.Load(1)&&d.ClubEvent.player==e.player,"event and affected player survive reload");
            int cash=d.Data.cash;d.ResolveClubEvent(0);
            Check(d.Data.cash==cash-9500&&d.Data.players[e.player].injuryWeeks==1,"treatment trades cash for a week of recovery");
            bool duplicate=false;try{d.ResolveClubEvent(0);}catch(InvalidOperationException){duplicate=true;}
            Check(duplicate&&d.Data.cash==cash-9500,"event cannot collect or spend twice");
            d.Advance();Check(d.Data.players[e.player].injuryWeeks==0&&d.ClubEvent.week==2,"recovery and next event on week advance");
            d.Data.clubEvent.kind=0;d.Data.cohesion=15;cash=d.Data.cash;d.ResolveClubEvent(0);
            Check(d.Data.cash==cash+14000&&d.Data.cohesion==9,"sponsor choice earns cash at a cohesion cost");
            var outgoing=d.Data.players[subject];outgoing.age=35;
            d.Data.year=Enumerable.Range(2030,5000).First(y=>NativeCareer.Hash(subject+"/in-season-retirement/"+y+"/3")%10000<NativeCareer.MidSplitRetirementBasisPoints(35));
            // Force a late-career player's rare weekly roll while preserving the game entry point.
            d.Advance();
            Check(outgoing.retired&&!d.Data.market.Contains(subject)&&!d.Contracted.Contains(subject)&&d.Data.history.Any(h=>h.players.Any(x=>x.id==subject)),"mid-split retirement preserves match history and removes player from market and lineup");
            var ai=d.Data.teams[0];int old=ai.roster[0];d.Data.players[old].age=40;
            d.Data.stage="Offseason";d.NextSeason();
            Check(d.Data.players[old].retired&&ai.roster[0]>=0&&ai.roster[0]!=old&&d.Data.players[ai.roster[0]].team==0,"AI covers offseason retirements");
            Check(NativeCareer.RetirementChance(23)==0&&NativeCareer.RetirementChance(24)==1&&NativeCareer.RetirementChance(28)>NativeCareer.RetirementChance(27)&&NativeCareer.MidSplitRetirementBasisPoints(28)<50,"age increases retirement odds and mid-split rolls are rare");
            Debug.Log("League Manager weekly club events verified financial choices, recovery, save persistence and mid-split and offseason retirements.");
        }
        static void VerifyExtensions(string dir)
        {
            var c=new NativeCareer(dir);c.Fresh(1,2);
            foreach(int id in c.Contracted){c.Data.players[id].age=22;c.Data.players[id].years=2;}
            int player=c.Club.roster[0],expire=c.Club.roster[1];
            var p=c.Data.players[player];p.salary=184000;p.ratings=Enumerable.Repeat(76,14).ToArray();
            p.years=c.Data.players[expire].years=1;
            c.Data.year=Enumerable.Range(2026,10000).First(y=>{
                c.Data.year=y;return !c.ExtensionOffer(player).willing&&c.ExtensionOffer(player,true).willing;
            });
            c.Save();int cash=c.Data.cash;
            Check(!c.Renew(player)&&c.Data.cash==cash&&p.years==1,"rejected extension does not spend or change the contract");
            Check(c.Load(1)&&!c.Renew(player)&&c.Data.cash==cash,"same offer stays refused after reload");
            Check(!c.SaleOffer(player).willing,"no full-price sale shortcut after a rejected renewal");
            int buyer=Enumerable.Range(0,60).First(i=>i!=c.Data.club&&c.Data.teams[i].region==c.Club.region);
            var incumbent=c.Data.players[c.Data.teams[buyer].roster[0]];
            incumbent.ratings=Enumerable.Repeat(62,14).ToArray();
            int normalFee=c.TransferAskingPrice(player);c.SetTransferListing(player,true);
            var listedBid=c.SaleOffer(player);
            Check(listedBid.willing&&listedBid.fee==normalFee/5,"listed player gets a credible cut-price bid");
            Check(c.TransferListings.Single()==player&&c.TransferAskingPrice(player)==normalFee/5&&c.Data.cash==cash&&c.Club.roster[0]==player,"refused player can be listed for a fifth, not sold automatically");
            Check(c.Load(1)&&c.TransferListings.Single()==player&&c.TransferAskingPrice(player)==normalFee/5,"listing and asking price survive reload");
            c.SetTransferListing(player,false);
            Check(!c.TransferListings.Any()&&c.TransferAskingPrice(player)==normalFee,"delisting restores the normal asking price");
            var q=c.ExtensionOffer(player,true);
            Check(c.Renew(player,true)&&c.Data.players[player].salary==230000&&c.Data.players[player].years==2&&c.Data.cash==cash-q.fee,"stronger offer can close on its exact terms");
            Check(c.ExtensionOffer(player).wage==0,"cannot stack one-year renewals in a season");
            c.Data.stage="Offseason";c.NextSeason();
            Check(c.Data.players[player].team==c.Data.club&&c.Data.players[player].years==1&&c.Data.players[player].salary==230000,"agreed contract survives rollover without hidden wage change");
            Check(c.Data.players[expire].team==-1&&!c.Contracted.Contains(expire)&&c.Data.contractDepartures.Any(x=>x.StartsWith(c.Data.players[expire].name)),"expired unextended contract leaves the club");
            Debug.Log("League Manager contract extensions verified stable refusals, wage negotiation, cheap listings, one fee, and real expiry.");
        }
        [MenuItem("League Manager/Test native career")]
        public static void Verify()
        {
            NativeRecruitmentChecks.Verify();
            NativeFinanceChecks.Verify();
            NativeAcademyMarketChecks.Verify();
            NativeClubMarketChecks.Verify();
            var dir=Path.Combine(Path.GetTempPath(),"league-native-"+Guid.NewGuid().ToString("N"));
            try
            {
                VerifyClubEventsAndRetirements(Path.Combine(dir,"club-events"));
                VerifyExtensions(Path.Combine(dir,"contract-tests"));
                var c=new NativeCareer(dir);c.Fresh(1,2);
                Check(c.Data.teams.Count==60&&c.Ready&&c.Data.players.Count>=328,"roster seed");
                Check(c.Seed.champions.Select(x=>x.name).Distinct().Count()==116,"season 3 champion count");
                int cash=c.Data.cash;c.TeamBuild(1);
                Check(c.Data.cash==cash-NativeCareer.TeamActivityCosts[1]&&c.Data.cohesion==8&&!c.CanTeamBuild,"team building cost and weekly cap");
                var d=c.Draft();d.Finish();
                Check(d.Moves.Count==20&&d.Moves.Select(m=>m.champion).Distinct().Count()==20&&d.Picks.All(p=>p.All(x=>!string.IsNullOrEmpty(x))),"draft legality");
                c.Data.draft=d.Moves;c.Save();
                var json=c.Prepare();var packet=MatchPacket.Parse(json);
                Check(packet.frames.Length>=26&&packet.frames.Any(x=>x.IsObjective),"native event timeline");
                Check(packet.laneStats&&packet.frames.Last().players.All(x=>x.laneDeaths<=x.deaths&&x.laneDeaths==x.lanePositioning+x.laneCover+x.laneGank+x.laneDuel&&(x.role==3||x.laneDeaths==0))&&
                    packet.frames[14].players[3].laneDeaths==packet.frames.Last().players[3].laneDeaths,"ADC lane deaths exclude fights and post-lane deaths");
                Check(json==c.Prepare(),"pending result stable");
                var opposing=packet.frames[0].players.Skip(5).Select(x=>x.champion).ToArray();
                var picks=new[]{packet.frames[0].players.Take(5).Select(x=>x.champion).ToArray(),opposing};
                bool foundSteal=false;
                for(int seed=1;seed<=12;seed++)
                {
                    var mode=NativeSimulation.Play(c,c.Data.club,c.Opponent,c.ActivePlan,c.EnemyPlan,picks,seed);
                    var replay=MatchPacket.Parse(JsonUtility.ToJson(mode));
                    foundSteal|=replay.frames.Any(x=>x.objectiveStolen);
                }
                Check(foundSteal,"contested objectives produce creditable smite steals");
                var older=NativeSimulation.Play(c,c.Data.club,c.Opponent,c.ActivePlan,c.EnemyPlan,picks,71,objectiveSteals:false);
                Check(!older.objectiveSteals&&older.frames.All(x=>!x.objectiveStolen),"older pending fixture uses original rules");
                int minute=NativeCareer.CoachingMinutes[0];
                var coached=MatchPacket.Parse(c.CoachMatch(minute,2));
                Check(coached.coachFirst==2&&coached.frames.Take(minute+1).Zip(packet.frames,(a,b)=>JsonUtility.ToJson(a)==JsonUtility.ToJson(b)).All(x=>x),"coaching never rewrites played minutes");
                bool locked=false;try{c.CoachMatch(minute,1);}catch(InvalidOperationException){locked=true;}
                Check(locked,"coaching call cannot be rerolled");
                c.CoachMatch(NativeCareer.CoachingMinutes[1],3);json=c.Prepare();
                Check(MatchPacket.Parse(json).coachSecond==3,"second call persisted");
                var specialist=c.Offer(7,1,0);var mentor=c.Offer(7,1,1);
                Check(!specialist.attributes.SequenceEqual(mentor.attributes)&&NativeCareer.StaffAttributesFor(7).Contains("Efficiency"),"distinct staff candidates");
                Check(c.NewYouthNotice,"academy arrival notice");c.SeeYouthNotice();
                Check(!c.NewYouthNotice,"academy notice dismisses");
                int prev=c.Data.week,history=c.Data.history.Count,opp=c.Opponent;
                var restored=new NativeCareer(dir);Check(restored.Load(1)&&restored.Data.pending==json,"pending recovery");
                restored.Advance();Check(restored.Data.week==prev+1&&restored.Data.pending==null&&restored.Data.history.Count>history,"weekly settlement");
                Check(restored.Data.history.Count(h=>h.a==restored.Data.club&&h.b==opp)==1,"one result recorded");
                Check(restored.Data.financeCosts>=restored.WeeklyPayroll+4500&&restored.Data.financeIncome<65000,"income and costs replace cash windfalls");
                restored.Copy(2);Check(restored.Load(1)&&restored.Data.week==prev+1&&restored.Exists(2),"independent slot copy");
                restored.Hire(3,0);restored.Scout(1);Check(restored.Data.scouted==1,"staff and scout");
                restored.Export();Check(restored.ImportNative(restored.ExportPath,3),"native export roundtrip");
                restored.Fresh(4,60,"Test Academy","TST","LCK");
                Check(!restored.Ready&&restored.Club.roster.All(x=>x==-1),"empty custom club");
                for(int r=0;r<5;r++)restored.Sign(restored.Data.market.First(i=>restored.Data.players[i].role==r&&restored.RecruitmentOffer(i).willing));
                Check(restored.Ready,"custom recruitment");
                var m=restored.Prepare();MatchPacket.Parse(m);
                restored.Advance();Check(restored.Data.week==1,"custom fixture advance");
                var player=restored.Data.players[restored.Club.roster[4]];
                player.ratings=Enumerable.Repeat(68,14).ToArray();player.potential=77;player.age=21;
                foreach(var support in restored.Data.players.Where(x=>x.role==4)){support.seasonGames=10;support.seasonWards=210;support.seasonAssists=45;}
                player.seasonAssists=112;player.seasonWards=530;
                restored.Data.stage="Offseason";restored.NextSeason();
                Check(player.potential>77&&player.seasonGames==0&&restored.Data.lastBreakouts.Any(x=>x.StartsWith(player.name)),"support breakout raises potential and resets season counters");
                Debug.Log("League Manager native career verified 60 clubs, 116 champions, 20 legal draft moves, native simulation, save recovery, staff, scout, import/export and custom club.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

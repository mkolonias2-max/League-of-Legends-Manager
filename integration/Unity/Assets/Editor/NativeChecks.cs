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

using System;
using System.IO;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    static class NativeFinanceChecks
    {
        static void Check(bool v,string message){if(!v)throw new InvalidOperationException("Native finances: "+message);}
        static void SignLeanRoster(NativeCareer c)
        {
            for(int r=0;r<5;r++)c.Sign(c.Data.market.Single(i=>c.Data.players[i].regionalTrialist&&c.Data.players[i].role==r));
            for(int role=0;role<NativeCareer.StaffRoles.Length;role++)c.Hire(role,0);
        }
        static void VerifyEstablishedCareer(string dir)
        {
            var c=new NativeCareer(dir);c.Fresh(3,60,"Club Repair","REPR","LCK");SignLeanRoster(c);
            var d=c.Data;
            int[] roster=c.Club.roster.ToArray();
            int[] salaries=roster.Select(id=>d.players[id].salary).ToArray();
            foreach(int id in roster)
                d.players[id].ratings=Enumerable.Repeat(id==roster[2]?81:69,14).ToArray();
            int candidate=d.market.First(id=>d.players[id].role==0&&!d.players[id].regionalTrialist);
            d.players[candidate].ratings=Enumerable.Repeat(78,14).ToArray();
            int star=d.market.First(id=>id!=candidate&&d.players[id].role==0&&!d.players[id].regionalTrialist);
            d.players[star].ratings=Enumerable.Repeat(94,14).ToArray();
            Check(!c.RecruitmentOffer(candidate).willing,"78-rated established starter is out of reach for a new club");
            d.year=2030;d.week=0;d.cash=8000;d.boardDebt=160000;d.financeRulesVersion=1;
            // A 4-season expansion career with two consecutive winning records and a
            // new season whose table has already reset. Unrelated fixtures and playoffs must not count.
            int[] wins={5,6,8,9};
            for(int y=0;y<4;y++)for(int w=0;w<14;w++)
                d.history.Add(new NativeHistory{year=2026+y,week=w,a=d.club,b=1,winner=w<wins[y]?d.club:1,stage="Regional"});
            d.history.Add(new NativeHistory{year=2029,week=14,a=d.club,b=1,winner=d.club,stage="World playoffs"});
            d.history.Add(new NativeHistory{year=2029,week=8,a=2,b=1,winner=2,stage="Regional"});
            c.Prepare();string pending=d.pending;
            string initial=File.ReadAllText(Path.Combine(dir,"career-3.json"));
            var repaired=new NativeCareer(dir);Check(repaired.Load(3),"resume 1.1.3 career in original slot");
            var save=repaired.Data;
            Check(repaired.Reputation==69&&repaired.ProvenClubReputation==16,"previous winning records count with an empty current table");
            Check(repaired.WeeklyEarnedSponsorship==16100&&repaired.ProjectedWeeklyNet>=0,"lean club can operate without selling prospects");
            Check(repaired.RecruitmentOffer(candidate).willing&&repaired.RecruitmentOffer(candidate).affordable,"a 78-rated role upgrade is accessible");
            Check(!repaired.RecruitmentOffer(star,true).willing,"elite recruits still reject a modest club");
            Check(save.historicalSponsorSettlement>50000&&save.boardDebt==160000,"bounded backpay repairs runway without adding or erasing debt");
            Check(save.year==2030&&save.week==0&&save.history.Count==58&&save.pending==pending&&
                repaired.Club.roster.SequenceEqual(roster)&&roster.Select(id=>save.players[id].salary).SequenceEqual(salaries),"preserve seasons, history, roster, salaries and pending match");
            string backup=Path.Combine(dir,"career-3.json.before-finance-v2");
            Check(File.Exists(backup)&&initial==File.ReadAllText(backup),"preserve pre-migration slot automatically");
            int recoveredCash=save.cash;
            Check(repaired.Load(3)&&repaired.Data.cash==recoveredCash,"no repeat sponsor payouts");
            repaired.Advance();
            int bookedOperatingCosts=repaired.Data.financeCosts-repaired.Data.financeDebtPayment;
            Check(repaired.Data.financeDebtPayment<=Math.Max(0,(repaired.Data.financeIncome-bookedOperatingCosts)/4),
                "reserve operating room rather than using all operating gains to repay debt");
        }
        public static void Verify()
        {
            var dir=Path.Combine(Path.GetTempPath(),"league-finance-"+Guid.NewGuid().ToString("N"));
            try
            {
                var c=new NativeCareer(dir);c.Fresh(1,60,"Lean Test","LEAN","LCK");
                SignLeanRoster(c);
                int start=c.Data.cash;
                Check(start>45000&&c.ProjectedWeeklyNet>=0,"low-cost expansion has a viable week-one budget");
                int oldProjected=c.ProjectedWeeklyNet-(c.WeeklyLeagueShare+c.WeeklyExpansionSupport-21000);
                Check(oldProjected<-18000,"previous revenue reproduces the substantial weekly loss");
                foreach(var p in c.Data.players.Where(p=>p.team>=0&&p.team!=c.Data.club))
                    p.ratings=Enumerable.Repeat(97,14).ToArray();
                for(int w=0;w<14;w++)
                {
                    c.Advance();
                    Check(c.Data.cash>35000&&c.Data.boardDebt==0,"lean expansion avoids bailout in a losing run");
                }
                Check(c.Club.losses>=9,"opponents were sufficiently strong to test losing economics");
                var stressed=new NativeCareer(dir);stressed.Fresh(2,60,"Stress Test","STRS","LCK");SignLeanRoster(stressed);
                for(int role=0;role<NativeCareer.StaffRoles.Length;role++)
                {
                    var existing=stressed.Data.staff.Single(x=>x.role==role);
                    existing.wage=stressed.Offer(role,2).wage;
                    existing.rank=2;
                }
                int debt=75000;
                stressed.Data.boardDebt=debt;
                Check(stressed.ProjectedWeeklyNet<-26000&&stressed.CashRunwayWeeks<6,"premium staffing still burns cash");
                stressed.Advance();
                Check(stressed.Data.financeDebtPayment==0&&stressed.Data.boardDebt==debt,"no repayments out of operating losses");

                // Write a legacy cash-strapped save with previously paid costs and a live match.
                int savedPlayer=c.Club.roster[0], savedWage=c.Data.players[savedPlayer].salary;
                c.Prepare();string replay=c.Data.pending;
                c.Data.cash=-46000;c.Data.boardDebt=141000;c.Data.financeRulesVersion=0;c.Save();
                var migrated=new NativeCareer(dir);
                Check(migrated.Load(1),"load legacy career");
                var d=migrated.Data;
                Check(d.cash>0&&d.expansionTransitionGrant>0&&d.boardDebt==141000,"one-off catch-up restores cash without increasing debt");
                Check(d.pending==replay&&migrated.Club.roster[0]==savedPlayer&&d.players[savedPlayer].salary==savedWage,"migration preserves fixtures and contracts");
                int settledCash=d.cash;Check(migrated.Load(1)&&migrated.Data.cash==settledCash,"no duplicate catch-up");
                migrated.Advance();
                Check(migrated.Data.financeDebtPayment<=Math.Max(0,migrated.Data.financeIncome-migrated.WeeklyCosts),"repayments cannot turn operating profit into a loss");
                VerifyEstablishedCareer(dir);
                Debug.Log($"League Manager finances verified {c.Club.losses} losses in 14 weeks, healthy lean budget, premium cash burn, and one-time legacy support.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

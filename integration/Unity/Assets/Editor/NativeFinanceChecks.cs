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
                Debug.Log($"League Manager finances verified {c.Club.losses} losses in 14 weeks, healthy lean budget, premium cash burn, and one-time legacy support.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

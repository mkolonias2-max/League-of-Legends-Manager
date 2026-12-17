using System;
using System.IO;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    public static class NativeRecruitmentChecks
    {
        static void Check(bool condition,string subject)
        {
            if(!condition)throw new InvalidOperationException("Native recruitment regression: "+subject);
        }
        static void Refuses(Action sign,string subject)
        {
            try{sign();}
            catch(InvalidOperationException){return;}
            throw new InvalidOperationException("Recruitment unexpectedly accepted: "+subject);
        }

        public static void Verify()
        {
            string dir=Path.Combine(Path.GetTempPath(),"league-recruit-"+Guid.NewGuid().ToString("N"));
            try
            {
                var career=new NativeCareer(dir);
                career.Fresh(1,60,"New Regional","NWR","LCK");
                int candidate=career.Data.market[0];
                var star=career.Data.players[candidate];
                star.ratings=Enumerable.Repeat(90,14).ToArray();
                int cash=career.Data.cash;
                Check(!career.RecruitmentOffer(candidate).willing&& !career.RecruitmentOffer(candidate,true).willing,"a star rejects an unknown club even with premium");
                Refuses(()=>career.Sign(candidate),"star joining an unknown club");
                Check(cash==career.Data.cash&&star.team==-1,"refusal leaves cash and roster unchanged");
                for(int role=0;role<5;role++)
                {
                    int local=career.Data.market.First(i=>career.Data.players[i].role==role&&career.RecruitmentOffer(i).willing);
                    career.Sign(local);
                }
                Check(career.Ready,"an unknown club can field a full low-budget roster");
                var originalYouth=career.Data.youth.ToArray();
                Check(originalYouth.Length==3&&career.NextYouthWeek==4&&career.CanRerollYouth,"opening youth batch and next arrival");
                career.Advance();career.Advance();career.Advance();
                Check(career.Data.latestYouth.Count==2&&originalYouth.All(career.Data.youth.Contains),"midseason youth adds to, not replaces, existing intake");
                var wave=career.Data.latestYouth.ToArray();
                career.Reroll();
                Check(!career.CanRerollYouth&&wave.All(i=>!career.Data.youth.Contains(i))&&originalYouth.All(career.Data.youth.Contains),"reroll replaces only the latest wave once");
                var reload=new NativeCareer(dir);
                Check(reload.Load(1)&&reload.Data.youthArrivalWeek==3&&reload.Data.latestYouth.SequenceEqual(career.Data.latestYouth),"recruitment state survives reload");

                career.Fresh(2,2);
                // Deterministic market valuation: give a specific contracted player's buyer a
                // reputation and a clear role upgrade irrespective of the randomized seed.
                career.Club.wins=20;career.Club.losses=0;
                int seller=Enumerable.Range(0,career.Data.teams.Count)
                    .First(i=>i!=career.Data.club&&career.Data.teams[i].region==career.Club.region);
                var sellingClub=career.Data.teams[seller];
                int id=sellingClub.roster[0];
                var contracted=career.Data.players[id];
                contracted.ratings=Enumerable.Repeat(76,14).ToArray();contracted.salary=200000;
                int ownStarter=career.Club.roster[0];
                career.Data.players[ownStarter].ratings=Enumerable.Repeat(63,14).ToArray();
                cash=career.Data.cash;
                var incoming=career.RecruitmentOffer(id);
                Check(career.TransferTargets(0).Contains(id)&&incoming.willing&&incoming.affordable,"find a contracted buying target");
                career.BuyTransfer(id);
                Check(contracted.team==career.Data.club&&career.Club.bench.Contains(id)&&career.Data.cash==cash-incoming.fee,"cash purchase moves the player");
                Check(sellingClub.roster[0]!=id&&career.Data.players[sellingClub.roster[0]].team==seller&&career.Lineup(seller).Length==5,"seller immediately replaces the starter");
                int biddingTeam=Enumerable.Range(0,career.Data.teams.Count)
                    .First(i=>i!=career.Data.club&&i!=seller&&career.Data.teams[i].region==career.Club.region);
                career.Data.players[career.Data.teams[biddingTeam].roster[0]].ratings=Enumerable.Repeat(65,14).ToArray();
                var bid=career.SaleOffer(id);
                Check(bid.willing&&bid.fee>0,"regional buying club makes bench-player bid");
                cash=career.Data.cash;int displaced=career.Data.teams[bid.club].roster[0];
                career.SellTransfer(id);
                Check(!career.Club.bench.Contains(id)&&career.Data.cash==cash+bid.fee&&contracted.team==bid.club,"sale credits fee and transfers contract");
                Check(career.Data.teams[bid.club].roster[0]==id&&career.Data.teams[bid.club].bench.Contains(displaced),"buyer retains its displaced player as a reserve");
                Debug.Log("League Manager recruitment verified ambition, custom viability, rolling intake, save persistence, and roster-safe cash transfers in both directions.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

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
                var trialists=career.Data.market.Select(i=>career.Data.players[i]).Where(p=>p.regionalTrialist).ToArray();
                Check(trialists.Length==5&&trialists.Select(p=>p.role).Distinct().Count()==5&&
                    trialists.All(p=>p.Overall>=72&&p.Overall<=76&&career.RecruitmentOffer(p.id).willing),
                    "five affordable starter-grade candidates with ordinary interest");
                foreach(var trialist in trialists)career.Sign(trialist.id);
                Check(career.Ready&&career.Data.cash>150000,"full starting five without draining the opening budget");
                // Recreate an older serialized club that already signed and trained one of
                // the weaker starters. Migration must not replace or retune that player.
                var oldStarter=trialists[0];
                oldStarter.regionalTrialist=false;
                oldStarter.ratings=Enumerable.Repeat(62,14).ToArray();
                int priorFunding=career.Data.cash;uint priorRng=career.Data.rng;
                career.Data.regionalTrialistsIntroduced=false;career.Save();
                Check(career.Load(1),"load pre-balance save");
                var upgrades=career.Data.market.Where(i=>career.Data.players[i].regionalTrialist).ToArray();
                int upgrade=upgrades.Single(i=>career.Data.players[i].role==oldStarter.role);
                Check(upgrades.Length==5&&career.Club.roster[oldStarter.role]==oldStarter.id&&
                    career.Data.players[oldStarter.id].Overall==62&&career.Data.cash==priorFunding&&career.Data.rng==priorRng,
                    "migration adds options without rewriting players, funds or rng");
                Check(career.Load(1)&&career.Data.market.Count(i=>career.Data.players[i].regionalTrialist)==5,
                    "reloading does not duplicate trialists");
                Check(career.RecruitmentOffer(upgrade).willing,"trialist is interested in an existing weak lineup");
                career.Sign(upgrade);career.Promote(upgrade);
                Check(career.Club.roster[oldStarter.role]==upgrade&&career.Club.bench.Contains(oldStarter.id),
                    "existing club can sign and promote a genuine upgrade");
                var originalYouth=career.Data.youth.ToArray();
                Check(originalYouth.Length==2&&career.NextYouthWeek==5&&career.CanRerollYouth,"opening youth batch and next arrival");
                for(int i=0;i<4;i++)career.Advance();
                Check(career.YouthIntakeUsed==3&&career.NewYouthNotice&&career.Data.latestYouth.Count==1&&originalYouth.All(career.Data.youth.Contains),"midseason youth adds to, not replaces, existing intake");
                var wave=career.Data.latestYouth.ToArray();
                career.Reroll();
                Check(!career.CanRerollYouth&&wave.All(i=>!career.Data.youth.Contains(i))&&originalYouth.All(career.Data.youth.Contains),"reroll replaces only the latest wave once");
                var reload=new NativeCareer(dir);
                Check(reload.Load(1)&&reload.Data.youthArrivalWeek==4&&reload.YouthIntakeUsed==3&&reload.Data.latestYouth.SequenceEqual(career.Data.latestYouth),"recruitment state survives reload");

                for(int i=0;i<5;i++)reload.Advance();
                Check(reload.YouthIntakeUsed==4&&reload.NextYouthWeek==-1&&reload.Data.youth.Count==4,"full season spread across three batches, reroll never adds a slot");
                reload.Sign(reload.Data.latestYouth.Single());reload.Hire(3,0);
                Refuses(()=>reload.Scout(1),"signing a prospect doesn't reopen a season slot");
                var before=reload.Data.youth.ToArray();
                reload.Data.academyIntakeYear=0;reload.Save();
                Check(reload.Load(1)&&reload.YouthIntakeUsed==4&&reload.Data.youth.SequenceEqual(before),"legacy oversize intake preserved without new slots");
                reload.Data.stage="Offseason";reload.NextSeason();
                Check(reload.YouthIntakeUsed==2&&reload.NextYouthWeek==5,"next season resets the intake limit");
                reload.Scout(1);
                Check(reload.YouthIntakeUsed==3&&reload.NextYouthWeek==10,"scouted signing pathway uses the next scheduled slot");

                career.Fresh(2,2);
                // Deterministic market valuation: give a specific contracted player's buyer a
                // reputation and a clear role upgrade irrespective of the randomized seed.
                career.Club.wins=20;career.Club.losses=0;
                int seller=Enumerable.Range(0,career.Data.teams.Count)
                    .First(i=>i!=career.Data.club&&career.Data.teams[i].region==career.Club.region);
                var sellingClub=career.Data.teams[seller];
                int id=sellingClub.roster[0];
                var contracted=career.Data.players[id];
                contracted.ratings=Enumerable.Repeat(76,14).ToArray();contracted.salary=200000;contracted.years=1;
                // Give the selling club a real succession option; no generated cover.
                int cover=career.Data.market.First(i=>career.Data.players[i].role==0);
                career.Data.players[cover].ratings=Enumerable.Repeat(71,14).ToArray();career.Data.players[cover].salary=180000;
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
                career.Fresh(3,2);
                // Offer one qualified buyer per role while preserving its full roster.
                int target=Enumerable.Range(0,career.Data.teams.Count)
                    .First(i=>i!=career.Data.club&&career.Data.teams[i].region==career.Club.region);
                var targetClub=career.Data.teams[target];
                for(int r=0;r<3;r++)
                {
                    int starter=career.Club.roster[r];
                    career.Data.players[starter].ratings=Enumerable.Repeat(76,14).ToArray();
                    career.Data.players[starter].salary=225000;
                    career.Data.players[targetClub.roster[r]].ratings=Enumerable.Repeat(66,14).ToArray();
                }
                int backup=career.Data.market.First(i=>career.Data.players[i].role==0&&career.RecruitmentOffer(i).willing&&career.RecruitmentOffer(i).affordable);
                career.Sign(backup);
                int immediate=career.Club.roster[0];
                var starterBid=career.SaleOffer(immediate);
                Check(starterBid.willing&&starterBid.sellingStarter&&starterBid.replacementId==backup&&!starterBid.leavesVacancy,"bid previews automatic same-role cover");
                career.SellTransfer(immediate);
                Check(career.Ready&&career.Club.roster[0]==backup&&!career.Club.bench.Contains(backup),"starter sale promotes the reserve and keeps lineup viable");

                int uncovered=career.Club.roster[1];cash=career.Data.cash;
                var uncoveredBid=career.SaleOffer(uncovered);
                Check(uncoveredBid.willing&&uncoveredBid.leavesVacancy&&uncoveredBid.replacementId==-1,"uncovered vacancy disclosed");
                Refuses(()=>career.SellTransfer(uncovered),"uncovered starter sale without explicit confirmation");
                Check(career.Data.cash==cash&&career.Club.roster[1]==uncovered,"unconfirmed sale has no side effects");
                career.SellTransfer(uncovered,true);
                Check(!career.Ready&&career.Club.roster[1]==-1&&career.Data.cash==cash+uncoveredBid.fee,"confirmed vacancy credits fee and leaves role open");
                Refuses(()=>career.Draft(),"starting draft with a vacant role");
                Refuses(()=>career.Advance(),"advancing with a vacant role");

                int unrealistic=career.Club.roster[2];
                career.Data.players[unrealistic].salary=3000000;
                Check(!career.SaleOffer(unrealistic).willing,"no interested club invents wage capacity");
                Debug.Log("League Manager recruitment verified ambition, custom viability, rolling intake, save persistence, and roster-safe cash transfers in both directions.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

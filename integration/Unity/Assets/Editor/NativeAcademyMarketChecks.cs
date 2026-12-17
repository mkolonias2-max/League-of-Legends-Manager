using System;
using System.IO;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    static class NativeAcademyMarketChecks
    {
        static void Check(bool v,string m){if(!v)throw new InvalidOperationException("Academy rights regression: "+m);}
        public static void Verify()
        {
            string dir=Path.Combine(Path.GetTempPath(),"academy-market-"+Guid.NewGuid().ToString("N"));
            try
            {
                var c=new NativeCareer(dir);c.Fresh(1,60,"Academy Market Test","AMKT","LCK");
                for(int r=0;r<5;r++)c.Sign(c.Data.market.Single(i=>c.Data.players[i].regionalTrialist&&c.Data.players[i].role==r));
                var p=c.Data.players[c.Data.youth[0]];
                p.age=18;p.potential=99;p.ratings=Enumerable.Repeat(76,14).ToArray();
                var weak=c.Data.players[c.Data.youth[1]];
                weak.potential=80;weak.ratings=Enumerable.Repeat(70,14).ToArray();
                int buyer=Enumerable.Range(0,60).First(i=>c.Data.teams[i].region==c.Club.region);
                var club=c.Data.teams[buyer];int starter=club.roster[p.role];
                for(int i=0;i<60;i++)
                {
                    if(i==buyer)continue;
                    var blocked=c.Data.players[c.Data.teams[i].roster[p.role]];
                    blocked.age=20;blocked.potential=99;blocked.years=4;
                    blocked.ratings=Enumerable.Repeat(93,14).ToArray();
                }
                var veteran=c.Data.players[starter];
                veteran.age=26;veteran.potential=81;veteran.years=1;
                veteran.ratings=Enumerable.Repeat(79,14).ToArray();
                club.bench.RemoveAll(i=>c.Data.players[i].role==p.role); // isolate a potential buyer with a development slot
                c.Club.tag=Enumerable.Range(0,200).Select(i=>"AMKT"+i)
                    .First(tag=>NativeCareer.Hash(tag+"/academy-interest/"+c.Data.year+"/4/"+p.id)%100<56);
                c.Save();
                for(int w=0;w<3;w++){c.Advance();Check(!c.AcademyBids().Any(),"no bids outside scouting windows");}
                c.Advance();
                var bid=c.AcademyBids(p.id).Single();
                Check(bid.buyer==buyer&&bid.fee>70000&&c.NewAcademyBids,"bid comes from the club with a realistic succession path");
                Check(!c.AcademyBids(weak.id).Any(),"ordinary prospect cannot be cashed in");
                c.SeeAcademyBids();
                var loaded=new NativeCareer(dir);Check(loaded.Load(1),"load bid");
                Check(loaded.AcademyBids(p.id).Single().fee==bid.fee&&!loaded.NewAcademyBids,"offer and dismissal persist");
                int cash=loaded.Data.cash,slots=loaded.Data.teams[buyer].bench.Count;
                loaded.SellAcademyRights(p.id,buyer);
                Check(loaded.Data.cash==cash+bid.fee&&!loaded.Data.youth.Contains(p.id)&&!loaded.Data.market.Contains(p.id),"rights sold once for actual cash");
                var newOwner=loaded.Data.teams[buyer];
                Check(newOwner.bench.Count==slots+1&&newOwner.bench.Contains(p.id)&&newOwner.roster[p.role]==starter&&loaded.Data.players[p.id].team==buyer,"buyer receives prospect as a reserve without displacing their starter");
                bool blockedAgain=false;try{loaded.SellAcademyRights(p.id,buyer);}catch(InvalidOperationException){blockedAgain=true;}
                Check(blockedAgain,"no duplicate sale");
                Debug.Log("League Manager academy bids verified buyer fit, offer persistence, one-time credit, and reserve ownership.");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

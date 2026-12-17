using System;
using System.IO;
using System.Linq;

namespace LeagueManager
{
    public static class NativeClubMarketChecks
    {
        static void Check(bool condition,string subject)
        {
            if(!condition)throw new InvalidOperationException("AI club market: "+subject);
        }
        public static void Verify()
        {
            string dir=Path.Combine(Path.GetTempPath(),"league-ai-market-"+Guid.NewGuid().ToString("N"));
            try
            {
                var career=new NativeCareer(dir);career.Fresh(1,0);
                var save=career.Data;
                var ours=career.Club.roster.ToArray();
                // Ensure a high-upside regional upgrade exists without relying on
                // the fresh-career random draw or weakening any other AI pairing.
                var clubs=Enumerable.Range(1,save.teams.Count-1).GroupBy(i=>save.teams[i].region).First(g=>g.Count()>1).Take(2).ToArray();
                var incumbent=save.players[save.teams[clubs[0]].roster[0]];
                incumbent.ratings=Enumerable.Repeat(50,14).ToArray();
                var strong=save.players[save.teams[clubs[1]].roster[0]];
                strong.ratings=Enumerable.Repeat(76,14).ToArray();
                strong.age=26;strong.years=1;strong.salary=150000;
                int reserve=save.players.Count;
                save.players.Add(new NativePlayer{id=reserve,team=clubs[1],role=0,name="Market test reserve",champion=strong.champion,
                    age=25,salary=150000,years=1,ratings=Enumerable.Repeat(75,14).ToArray()});
                save.teams[clubs[1]].bench.Add(reserve);
                save.week=4;
                career.Advance();
                Check(save.week==5,"week advanced through the career entry point");
                Check(save.clubDeals.Count==1,"one plausible deal in a weekly window");
                var deal=save.clubDeals[0];
                Check(deal.buyer!=deal.seller&&deal.buyer!=save.club&&deal.seller!=save.club&&deal.upgrade>=4,"no silent human transfers or lateral moves");
                Check(ours.SequenceEqual(career.Club.roster),"human lineup untouched");
                Check(save.teams.Where((_,i)=>i!=save.club).All(t=>t.roster.All(i=>i>=0)&&t.bench.Count<=5),"complete starters and capped benches");
                var registered=save.teams.SelectMany(t=>t.roster.Concat(t.bench)).Where(i=>i>=0).ToArray();
                Check(registered.Distinct().Count()==registered.Length,"no duplicate registration");
                Check(registered.Length==save.players.Count(p=>p.team>=0),"no player disappeared");
                Check(save.clubTreasuries[deal.buyer].cash>=85000,"cash reserve retained");
                int ownerCash=save.cash;
                career.ClubMarketWeek();
                Check(ownerCash==save.cash,"market does not alter human funds");
                Check(save.clubDeals.Count==1,"no second trade from a repeated checkpoint");
                career.Save();
                Check(career.Load(1)&&career.Data.clubDeals[0].player==deal.player&&career.Data.players[deal.player].team==deal.buyer,"deal and roster survive save/reopen");
                Console.WriteLine("AI club market regression checks passed");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
        }
    }
}

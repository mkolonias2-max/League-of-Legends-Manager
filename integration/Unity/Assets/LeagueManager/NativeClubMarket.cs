using System;
using System.Collections.Generic;
using System.Linq;

namespace LeagueManager
{
    [Serializable] public sealed class NativeClubDeal
    {
        public int player,buyer,seller,year,week,fee,wage,role,upgrade;
        public string reason;
    }

    [Serializable] public sealed class NativeClubTreasury
    {
        public int cash,year,stamp;
    }

    public sealed partial class NativeCareer
    {
        sealed class ClubBid
        {
            public int player,buyer,seller,replacement,fee,wage,upgrade,score;
        }

        public void ClubMarketWeek()
        {
            if(Data.stage!="Regional" || Data.week<5 || Data.week>=Data.schedule.Count || (Data.week-5)%5!=0)return;
            RunClubWindow(1);
        }

        public void ClubMarketOffseason()
        {
            if(Data.stage=="Regional" && Data.week==0)RunClubWindow(2);
        }

        int TransferGrant(int team)=>430000+Math.Max(0,ClubPull(team)-61)*40500;
        int BudgetForClub(int team)
        {
            var fund=Data.clubTreasuries!=null&&team<Data.clubTreasuries.Count?Data.clubTreasuries[team]:null;
            int grant=TransferGrant(team);
            return fund!=null&&fund.year==Data.year?fund.cash:Math.Min(grant*2,Math.Max(0,fund?.cash??0)+grant);
        }
        void ApplyClubFunds(int team,int delta)
        {
            if(team==Data.club)return;
            Data.clubTreasuries??=new List<NativeClubTreasury>();
            while(Data.clubTreasuries.Count<Data.teams.Count)Data.clubTreasuries.Add(new NativeClubTreasury());
            var fund=Data.clubTreasuries[team];
            if(fund.year!=Data.year){fund.cash=BudgetForClub(team);fund.year=Data.year;fund.stamp=-1;}
            fund.cash+=delta;
        }
        bool ClubCanBuy(int team,int fee,int wage)
        {
            var q=Data.teams[team];
            return BudgetForClub(team)-fee>=85000&&wage+q.roster.Concat(q.bench).Where(i=>i>=0).Sum(i=>Data.players[i].salary)
                <=1940000+Math.Max(0,ClubPull(team)-60)*39000;
        }
        void AddClubDeal(NativeClubDeal deal)
        {
            Data.clubDeals??=new List<NativeClubDeal>();
            Data.clubDeals.Insert(0,deal);
            if(Data.clubDeals.Count>80)Data.clubDeals.RemoveAt(Data.clubDeals.Count-1);
        }
        void PrepareClubMarket()
        {
            Data.clubDeals??=new List<NativeClubDeal>();
            for(int team=0;team<Data.teams.Count;team++)if(team!=Data.club)ApplyClubFunds(team,0);
            if(Data.clubMarketInitialized)return;
            // Each established AI club registers one resident academy reserve. This is
            // a roster addition, never a hidden replacement created to force a deal.
            Data.clubMarketInitialized=true;
            for(int team=0;team<Data.teams.Count;team++)
            {
                if(team==Data.club)continue;
                var club=Data.teams[team];
                if(club.bench.Count>=5||club.roster.Any(id=>id<0))continue;
                int role=Hash(club.tag+"/academy role")%5;
                var incumbent=Data.players[club.roster[role]];
                int gap=2+Hash(club.tag+"/academy gap")%6;
                string prefix=club.tag+" A"+Roles[role];
                string name=prefix;
                for(int suffix=2;Data.players.Any(p=>p.name==name);suffix++)name=prefix+suffix;
                var apprentice=new NativePlayer{id=Data.players.Count,team=team,age=19,role=role,
                    name=name,champion=incumbent.champion,years=2,trainer=1,salary=incumbent.salary*64/100,
                    potential=Math.Min(99,incumbent.Overall+6),ratings=incumbent.ratings.Select(x=>Math.Max(40,x-gap)).ToArray()};
                Data.players.Add(apprentice);club.bench.Add(apprentice.id);
            }
        }

        int ClubPull(int i)
        {
            if(i==Data.club)return Reputation;
            var c=Data.teams[i];
            int baseline=i<Seed.rows.Length?Seed.rows[i].@base:58;
            return Math.Max(45,Math.Min(99,baseline+(c.wins-c.losses)*17/(c.wins+c.losses+6)));
        }

        void RunClubWindow(int limit)
        {
            // Call only at an existing career checkpoint. No random-number stream
            // consumption: equivalent save states produce the same deals.
            if(Busy)return;
            PrepareClubMarket();
            int stamp=100+Data.week;
            if(Data.clubTreasuries.Where((x,i)=>i!=Data.club).Any(c=>c.stamp==stamp))return;
            foreach(var fund in Data.clubTreasuries)fund.stamp=stamp;
            var moved=new HashSet<int>();
            for(int trade=0;trade<limit;trade++)
            {
                ClubBid top=null;
                for(int seller=0;seller<Data.teams.Count;seller++)
                {
                    if(seller==Data.club||moved.Contains(seller))continue;
                    var source=Data.teams[seller];
                    foreach(int id in source.bench.Concat(source.roster).Where(id=>id>=0))
                    {
                        var p=Data.players[id];
                        if(p.team!=seller||Data.clubDeals.Any(d=>d.player==id&&d.year>=Data.year-1))continue;
                        int replacement=-1;
                        bool starter=source.roster[p.role]==id;
                        if(starter)
                        {
                            replacement=source.bench.Where(k=>Data.players[k].role==p.role&&p.Overall-Data.players[k].Overall<=3)
                                .OrderByDescending(k=>Data.players[k].Overall).DefaultIfEmpty(-1).First();
                            if(replacement<0||p.years>2)continue;
                        }
                        int fee=TransferValue(p)*(starter?95:73)/100;
                        int wage=Math.Max(45000,p.salary*112/100);
                        for(int buyer=0;buyer<Data.teams.Count;buyer++)
                        {
                            if(buyer==seller||buyer==Data.club||moved.Contains(buyer))continue;
                            var dest=Data.teams[buyer];
                            int current=dest.roster[p.role];
                            if(current<0||dest.bench.Count>=5)continue;
                            bool regional=dest.region==source.region;
                            var old=Data.players[current];
                            int improvement=p.Overall-old.Overall;
                            if(improvement<(regional?4:8))continue;
                            // Players prefer more stature and guaranteed starts; outside
                            // their league the relocation bar is higher than a local move.
                            int attraction=ClubPull(buyer)+8+(regional?5:0);
                            int expectation=Math.Max(p.Overall-5,ClubPull(seller)-(starter?0:10));
                            if(attraction<expectation)continue;
                            if(!ClubCanBuy(buyer,fee,wage))continue;
                            int weakness=dest.roster.Where(k=>k>=0).Sum(k=>Data.players[k].Overall)/5-old.Overall;
                            int score=improvement*6+Math.Max(0,weakness)*3+(regional?17:0)+
                                (starter?0:8)-fee/70000+(p.age<=23?4:0)+Hash(Data.year+"/"+Data.week+"/"+id+"/"+buyer)%9;
                            if(top==null||score>top.score)top=new ClubBid{player=id,seller=seller,buyer=buyer,replacement=replacement,
                                fee=fee,wage=wage,upgrade=improvement,score=score};
                        }
                    }
                }
                if(top==null)break;
                SettleClubBid(top);
                moved.Add(top.seller);moved.Add(top.buyer);
            }
        }

        void SettleClubBid(ClubBid bid)
        {
            var p=Data.players[bid.player];
            var source=Data.teams[bid.seller];var dest=Data.teams[bid.buyer];
            if(bid.replacement>=0)
            {
                source.bench.Remove(bid.replacement);
                source.roster[p.role]=bid.replacement;
            }
            else source.bench.Remove(p.id);
            dest.bench.Add(dest.roster[p.role]);dest.roster[p.role]=p.id;
            ApplyClubFunds(bid.buyer,-bid.fee);
            ApplyClubFunds(bid.seller,bid.fee);
            p.team=bid.buyer;p.salary=bid.wage;p.years=2;
            AddClubDeal(new NativeClubDeal{player=p.id,buyer=bid.buyer,seller=bid.seller,role=p.role,
                year=Data.year,week=Data.week,fee=bid.fee,wage=bid.wage,upgrade=bid.upgrade,
                reason=(source.region==dest.region?"Regional":"Cross-region")+" starter upgrade · "+
                    (bid.replacement>=0?"seller promoted academy cover":"seller released a reserve")});
        }
    }
}

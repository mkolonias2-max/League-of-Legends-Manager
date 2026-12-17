using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    [Serializable] public sealed class AcademyRightBid
    {
        public int player,buyer,fee,wage,closes;
        public bool seen,closed,sold;
        public string reason;
    }

    public sealed partial class NativeCareer
    {
        int AcademyBidDate=>Data.year*1000+Data.week;
        bool BidIsOpen(AcademyRightBid b)=>!b.closed&&b.closes>=AcademyBidDate&&
            b.player>=0&&b.player<Data.players.Count&&Data.youth.Contains(b.player)&&Data.players[b.player].team<0&&
            b.buyer>=0&&b.buyer<Seed.rows.Length&&b.buyer!=Data.club&&
            Data.teams[b.buyer].bench.Count<5&&!Data.teams[b.buyer].bench.Any(x=>Data.players[x].role==Data.players[b.player].role)&&ClubCanBuy(b.buyer,b.fee,b.wage);
        public IEnumerable<AcademyRightBid> AcademyBids(int id=-1)=>(Data.academyBids??new List<AcademyRightBid>())
            .Where(x=>(id<0||x.player==id)&&BidIsOpen(x)).OrderByDescending(x=>x.fee);
        public bool NewAcademyBids=>AcademyBids().Any(x=>!x.seen);
        public void SeeAcademyBids(){bool changed=false;foreach(var b in AcademyBids().Where(x=>!x.seen)){b.seen=true;changed=true;}if(changed)Save();}

        void ReviewAcademyMarket()
        {
            if(Data.stage!="Regional"||Data.week<=0||Data.week>=Data.schedule.Count)return;
            if(Data.academyBids==null)Data.academyBids=new List<AcademyRightBid>();
            foreach(var b in Data.academyBids.Where(x=>!x.closed).ToArray())if(!BidIsOpen(b))b.closed=true;
            if(Data.week>12||Data.week%4!=0)return; // Three scouting windows at most, not a weekly auction.
            foreach(int id in Data.youth.OrderByDescending(i=>Data.players[i].potential).ThenByDescending(i=>Data.players[i].Overall).ThenBy(i=>i))
            {
                var p=Data.players[id];
                bool fromOurIntake=p.academyHomegrown||(!Data.scoutedIds.Contains(id)&&!p.academyScouted);
                if(!fromOurIntake||p.age>20||p.team>=0||p.Overall<72||p.potential<90||
                   Data.academyBids.Any(b=>b.player==id)||Data.latestYouth.Contains(id)&&Data.week<=Data.youthArrivalWeek)continue;
                // Buyers check a prospect at sparse windows. Reopening or reloading never rerolls it.
                int pull=Mathf.Clamp(12+(p.potential-90)*4+(p.Overall-72)*2,12,60);
                if(Hash(Club.tag+"/academy-interest/"+Data.year+"/"+Data.week+"/"+id)%100>=pull)continue;
                var fits=new List<AcademyRightBid>();
                for(int buyer=0;buyer<Seed.rows.Length;buyer++)
                {
                    if(buyer==Data.club)continue;
                    var club=Data.teams[buyer];int starterId=club.roster[p.role];int stature=Seed.rows[buyer].@base;
                    if(starterId<0||club.bench.Count>=5||club.bench.Any(r=>Data.players[r].role==p.role))continue;
                    var starter=Data.players[starterId];
                    bool regional=club.region==Club.region;
                    if(!regional&&(p.potential<95||p.Overall<77||stature<81))continue;
                    if(p.Overall+11<starter.Overall||p.potential<starter.Overall+3)continue;
                    bool succession=starter.age>=25||starter.years<=1;
                    bool runway=starter.Overall<=p.Overall+5&&p.potential>=starter.potential-1;
                    if(!succession&&!runway)continue;
                    // If the buyer already fields a very young long-term starter,
                    // avoid hoarding the same role just because the prospect is tagged highly.
                    if(starter.age<=21&&starter.years>1&&starter.potential>=p.potential-2)continue;
                    if(!regional&&p.Overall<starter.Overall-4)continue;
                    int upside=p.potential-88, form=p.Overall-70;
                    int spread=Hash(Club.tag+"/scout-price/"+id+"/"+buyer)%9;
                    int value=45000+form*5600+upside*8500+(succession?17500:0)+spread*2000;
                    int ceiling=85000+Math.Max(0,stature-68)*6000;
                    if(value>ceiling*3/2)continue;
                    int fee=Math.Min(value,ceiling),wage=Math.Max(120000,p.salary);
                    if(!ClubCanBuy(buyer,fee,wage))continue;
                    fits.Add(new AcademyRightBid{player=id,buyer=buyer,fee=fee,
                        wage=wage,closes=AcademyBidDate+3,
                        reason=succession?"Succession plan behind "+starter.name:"Development slot with a path to start"});
                }
                if(fits.Count==0)continue;
                Data.academyBids.AddRange(fits.OrderByDescending(x=>x.fee).ThenBy(x=>Hash(id+"/"+x.buyer)).Take(2));
                break; // At most one prospect draws offers in a window.
            }
        }

        public void SellAcademyRights(int id,int buyer)
        {
            Guard();
            var bid=AcademyBids(id).SingleOrDefault(x=>x.buyer==buyer);
            if(bid==null)throw new InvalidOperationException("This academy bid is no longer available");
            var p=Data.players[id];var club=Data.teams[buyer];
            Data.youth.Remove(id);Data.scoutedIds.Remove(id);
            if(Data.latestYouth.Contains(id))
            {
                bool hadSeen=!NewYouthNotice;
                Data.rerolled=true;Data.latestYouth.Remove(id);
                if(hadSeen&&Data.latestYouth.Count>0)Data.seenYouthBatch=Data.latestYouth[0]+1;
            }
            foreach(var other in Data.academyBids.Where(x=>x.player==id)){other.seen=true;other.closed=true;}
            bid.sold=true;
            p.team=buyer;p.years=2;p.salary=bid.wage;p.focus=-1;
            club.bench.Add(id);Data.cash+=bid.fee;ApplyClubFunds(buyer,-bid.fee);
            AddClubDeal(new NativeClubDeal{player=id,buyer=buyer,seller=Data.club,role=p.role,
                year=Data.year,week=Data.week,fee=bid.fee,wage=bid.wage,reason="Academy rights · "+bid.reason});
            Save();
        }

        void DevelopAcademyExports()
        {
            if(Data.stage!="Regional"||Data.week%3!=0||Data.academyBids==null)return;
            foreach(var deal in Data.academyBids.Where(x=>x.sold))
            {
                var p=Data.players[deal.player];
                if(p.age>23||p.team<0||p.team==Data.club)continue;
                var club=Data.teams[p.team];
                if(!club.bench.Contains(p.id))continue;
                int stat=Focus(p);
                if(stat>=0)p.ratings[stat]=Math.Min(p.potential,p.ratings[stat]+2);
                int old=club.roster[p.role];
                if(old<0||p.Overall>=Data.players[old].Overall+2)
                {
                    club.bench.Remove(p.id);
                    if(old>=0)club.bench.Add(old);
                    club.roster[p.role]=p.id;
                }
            }
        }
    }
}

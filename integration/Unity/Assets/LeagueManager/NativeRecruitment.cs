using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    public sealed class RecruitQuote
    {
        public int fee, wage, club=-1;
        public bool willing, affordable, starting;
        public string source, reason;
    }

    public sealed partial class NativeCareer
    {
        public int Reputation
        {
            get
            {
                bool founded=Data.club>=Seed.rows.Length;
                int seed=founded?53:Seed.rows[Data.club].@base;
                int games=Club.wins+Club.losses;
                float season=(Club.wins-Club.losses)*21f/(games+6);
                int worlds=Data.champions.Skip(Math.Max(0,Data.champions.Count-5)).Count(x=>x.team==Data.club);
                return Mathf.Clamp(Mathf.RoundToInt(seed+season+Math.Min(9,worlds*3)),45,99);
            }
        }

        public RecruitQuote RecruitmentOffer(int id,bool premium=false)
        {
            if(id<0||id>=Data.players.Count)throw new ArgumentOutOfRangeException(nameof(id));
            var p=Data.players[id];
            if(p.team==Data.club)throw new InvalidOperationException("This player already plays for your club");
            bool transfer=p.team>=0, academy=!transfer&&Data.youth.Contains(id);
            if(!transfer&&!academy&&!Data.market.Contains(id))throw new InvalidOperationException("Player unavailable");
            int incumbent=Club.roster[p.role];
            bool positionOpen=incumbent<0;
            bool projectedStarter=positionOpen||Data.players[incumbent].Overall+2<=p.Overall;
            int marketWage=p.salary;
            int wage=premium&&!academy?marketWage+marketWage/4:marketWage;
            int fee=transfer?Discount(TransferValue(p)):SigningFee(p);
            var q=new RecruitQuote{fee=fee,wage=wage,club=p.team,starting=positionOpen,
                affordable=Data.cash>=fee&&(positionOpen||Club.bench.Count<5),
                source=transfer?Data.teams[p.team].name:academy?"Academy":"Free agent"};
            // Fixed per player; reopening the market or reloading never rerolls ambition.
            // Less established free agents value playing time. Strong players consider both
            // club stature and expected role, not just whether you can afford the fee.
            int ambitionVariation=(Hash("ambition:"+p.name)%7)-3;
            int ambition=academy?0:Mathf.Clamp(54+((p.Overall-67)*3)/2+ambitionVariation,48,96);
            if(transfer)
            {
                int sellerLevel=p.team<Seed.rows.Length?Seed.rows[p.team].@base:72;
                int sellerIsStarter=Data.teams[p.team].roster[p.role]==p.id?1:0;
                ambition=Math.Max(ambition,sellerLevel-(sellerIsStarter==1?4:14));
            }
            int pull=Reputation+(positionOpen?7:projectedStarter?4:-5)+(premium?6:0);
            // The local tier keeps five-role custom starts viable without making stars easy.
            bool regionalTrial=!transfer&&p.regionalTrialist&&Data.club>=Seed.rows.Length&&
                p.Overall<=76&&projectedStarter;
            bool local=!transfer&&p.Overall<=69&&positionOpen;
            q.willing=academy||local||regionalTrial||pull>=ambition;
            if(q.willing)
                q.reason=!positionOpen&&Club.bench.Count>=5?"Five-player bench full":
                    !q.affordable?"Not enough cash for the fee":
                    academy?"Eager to join the academy pathway":regionalTrial?"Regional trialist: wants a path to the starting five":local?"Wants a first-team opportunity":
                    premium?"Accepts the higher annual wage":projectedStarter?"Interested in competing for the starting role":"Open to joining as a reserve";
            else if(!premium&&pull+6>=ambition)
                q.reason="Would consider a 25% higher wage";
            else if(!projectedStarter)
                q.reason="Wants a bigger club or a clearer path to starting";
            else q.reason="Wants a more established or successful club";
            return q;
        }

        int TransferValue(NativePlayer p)
        {
            bool starting=Data.teams[p.team].roster[p.role]==p.id;
            int quality=Math.Max(0,p.Overall-62);
            int upside=p.age<=23?Math.Max(0,p.potential-p.Overall)*9000:0;
            return 95000+quality*quality*1900+Math.Max(1,p.years)*p.salary/5+upside+(starting?60000:0);
        }

        void Receive(NativePlayer p,RecruitQuote q)
        {
            Pay(q.fee);p.team=Data.club;p.years=2;p.salary=q.wage;
            if(q.starting)Club.roster[p.role]=p.id;
            else Club.bench.Add(p.id);
        }

        public void Sign(int id,bool premium=false)
        {
            Guard();
            if(!Data.market.Contains(id)&&!Data.youth.Contains(id))throw new InvalidOperationException("Player unavailable");
            var q=RecruitmentOffer(id,premium);
            if(!q.willing||!q.affordable)throw new InvalidOperationException(q.reason);
            Receive(Data.players[id],q);
            Data.market.Remove(id);Data.youth.Remove(id);Save();
        }

        public IEnumerable<int> TransferTargets(int role=-1)
        {
            return Data.teams.SelectMany((t,i)=>i==Data.club?Enumerable.Empty<int>():t.roster.Concat(t.bench))
                .Where(id=>id>=0&&(role<0||Data.players[id].role==role))
                .Distinct().OrderBy(id=>Data.players[id].Overall).ThenBy(id=>id);
        }

        public void BuyTransfer(int id,bool premium=false)
        {
            Guard();
            if(id<0||id>=Data.players.Count)throw new InvalidOperationException("Player unavailable");
            var p=Data.players[id];
            if(p.team<0||p.team==Data.club)throw new InvalidOperationException("Player is not on another club's roster");
            var seller=Data.teams[p.team];
            bool isStarter=seller.roster[p.role]==id;
            if(!isStarter&&!seller.bench.Contains(id))throw new InvalidOperationException("Player unavailable");
            var q=RecruitmentOffer(id,premium);
            if(!q.willing||!q.affordable)throw new InvalidOperationException(q.reason);
            if(isStarter)
            {
                int replacement=seller.bench.Where(k=>Data.players[k].role==p.role).OrderByDescending(k=>Data.players[k].Overall).DefaultIfEmpty(-1).First();
                if(replacement>=0)seller.bench.Remove(replacement);
                else
                {
                    float baseStrength=(float)seller.roster.Where(k=>k>=0&&k!=id).Select(k=>Data.players[k].Overall).DefaultIfEmpty(70).Average();
                    int level=Mathf.Clamp(Mathf.RoundToInt(baseStrength)-Roll(4,8),60,81);
                    replacement=Add(Handle(),p.role,level,Roll(19,23),p.team);
                }
                seller.roster[p.role]=replacement;
            }
            else seller.bench.Remove(id);
            Receive(p,q);Save();
        }

        public RecruitQuote SaleOffer(int id)
        {
            if(id<0||id>=Data.players.Count||!Club.bench.Contains(id))
                return new RecruitQuote{source="Transfer market",reason="Move this player to the bench to solicit bids"};
            var p=Data.players[id];
            var buyer=Data.teams.Select((t,i)=>new{t,i})
                .Where(v=>v.i!=Data.club&&v.t.bench.Count<5&&v.t.region==Club.region&&v.t.roster[p.role]>=0&&Data.players[v.t.roster[p.role]].Overall+2<=p.Overall)
                .OrderBy(v=>p.Overall-Data.players[v.t.roster[p.role]].Overall)
                .ThenBy(v=>Hash("bid:"+Data.year+":"+Data.week+":"+id+":"+v.i)).FirstOrDefault();
            if(buyer==null)return new RecruitQuote{source="Transfer market",reason="No regional club is seeking an upgrade at this position"};
            return new RecruitQuote{fee=TransferValue(p)*3/4,wage=p.salary,club=buyer.i,
                source=buyer.t.name,reason="Guaranteed starting role at buying club",willing=true,affordable=true,starting=true};
        }

        public void SellTransfer(int id)
        {
            Guard();
            var q=SaleOffer(id);
            if(!q.willing)throw new InvalidOperationException(q.reason);
            var p=Data.players[id];var buyer=Data.teams[q.club];int old=buyer.roster[p.role];
            Club.bench.Remove(id);buyer.bench.Add(old);buyer.roster[p.role]=id;
            p.team=q.club;p.years=2;Data.cash+=q.fee;Save();
        }

        bool SeedLocalFreeAgents()
        {
            if(Data.club<Seed.rows.Length||Data.regionalTrialistsIntroduced)return false;
            uint careerRng=Data.rng;
            try
            {
                // Add candidates, not ratings changes. Older saves get the same one-time
                // opportunity without disturbing an active match or the career RNG stream.
                for(int role=0;role<5;role++)
                {
                    int level=72+(Hash(Club.tag+":regional-trial:"+role)%5);
                    int id=Add(Handle(),role,level,Roll(22,27),-1);
                    var p=Data.players[id];
                    int shift=level-p.Overall;
                    for(int i=0;i<p.ratings.Length;i++)p.ratings[i]+=shift;
                    p.regionalTrialist=true;
                    Data.market.Add(id);
                }
                Data.regionalTrialistsIntroduced=true;
                return true;
            }
            finally{Data.rng=careerRng;}
        }

        void YouthBatch(int count,int startRole)
        {
            Data.latestYouth=new List<int>();Data.youthArrivalWeek=Data.week;
            for(int i=0;i<count;i++)
            {
                int level=Roll(0,99)<16?Roll(75,84):Roll(60,73);
                int id=Add(Handle(),(startRole+i)%5,level,Roll(17,19),-1);
                Data.youth.Add(id);Data.latestYouth.Add(id);
            }
        }

        void OpenRecruitmentSeason(bool ageProspects)
        {
            if(ageProspects)
            {
                foreach(int id in Data.youth.ToArray())
                {
                    var p=Data.players[id];
                    if(++p.age<=20)continue;
                    Data.youth.Remove(id);Data.market.Add(id);
                }
            }
            Data.rerolled=false;YouthBatch(3,Hash("opening-youth:"+Data.year)%5);
        }

        void RecruitmentWeek()
        {
            if(Data.stage!="Regional"||Data.week<=0||Data.week>=Data.schedule.Count||Data.week%3!=0)return;
            YouthBatch(2,(Data.year+Data.week/3*2)%5);
        }

        public int NextYouthWeek
        {
            get
            {
                int next=(Data.week/3+1)*3;
                return Data.stage=="Regional"&&next<Data.schedule.Count?next+1:-1;
            }
        }

        public bool CanRerollYouth=>!Busy&&!Data.rerolled&&Data.latestYouth!=null&&Data.latestYouth.Count>0&&Data.latestYouth.All(Data.youth.Contains);

        public void Reroll()
        {
            Guard();
            if(!CanRerollYouth)throw new InvalidOperationException("One reroll per season, before signing anyone from the latest intake");
            var current=Data.latestYouth;
            int startRole=Data.players[current[0]].role;
            Data.youth.RemoveAll(current.Contains);YouthBatch(current.Count,startRole);
            Data.rerolled=true;Save();
        }
    }
}

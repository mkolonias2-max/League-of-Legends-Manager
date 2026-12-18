using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;

namespace LeagueManager
{
    public sealed class RecruitQuote
    {
        public int fee, wage, club=-1, replacementId=-1;
        public bool willing, affordable, starting, sellingStarter, leavesVacancy;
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
                float season=(Club.wins-Club.losses)*(ProvenClubReputation>0?15f:21f)/(games+6);
                int worlds=Data.champions.Skip(Math.Max(0,Data.champions.Count-5)).Count(x=>x.team==Data.club);
                return Mathf.Clamp(Mathf.RoundToInt(seed+season+ProvenClubReputation+Math.Min(9,worlds*3)),45,99);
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
            if(transfer&&Data.teams[p.team].region!=Club.region)ambition+=4;
            int pull=Reputation+(positionOpen?7:projectedStarter?4:-5)+(premium?6:0);
            // The local tier keeps five-role custom starts viable without making stars easy.
            bool regionalTrial=!transfer&&p.regionalTrialist&&Data.club>=Seed.rows.Length&&
                p.Overall<=76&&projectedStarter;
            bool local=!transfer&&p.Overall<=69&&positionOpen;
            q.willing=academy||local||regionalTrial||pull>=ambition;
            bool hasCover=!transfer||Data.teams[p.team].roster[p.role]!=id||SellerCover(p,fee)>=0;
            if(!hasCover)
            {
                q.willing=false;q.reason="Current club will not sell without credible cover for this role";
            }
            else if(q.willing)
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
            Pay(q.fee);p.team=Data.club;p.transferListed=false;p.extensionRefusedYear=0;p.years=2;p.salary=q.wage;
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

        int SellerCover(NativePlayer departing,int fee)
        {
            int reserve=Data.teams[departing.team].bench.Where(k=>Data.players[k].role==departing.role)
                .OrderByDescending(k=>Data.players[k].Overall).DefaultIfEmpty(-1).First();
            if(reserve>=0&&Data.players[reserve].Overall+8>=departing.Overall)return reserve;
            if(departing.years>2&&fee<450000)return -1;
            return Data.market.Where(k=>{
                var p=Data.players[k];
                return p.team<0&&!p.regionalTrialist&&p.role==departing.role&&p.Overall+7>=departing.Overall&&
                    p.Overall<=ClubPull(departing.team)+10&&p.salary<=departing.salary*6/5&&p.salary/5<=fee/3;
            }).OrderByDescending(k=>Data.players[k].Overall).DefaultIfEmpty(-1).First();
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
            int sellerId=p.team,coverFee=0;
            if(isStarter)
            {
                int replacement=SellerCover(p,q.fee);
                if(replacement<0)throw new InvalidOperationException("The selling club has no replacement");
                if(!seller.bench.Remove(replacement))
                {
                    var cover=Data.players[replacement];
                    coverFee=cover.salary/5;cover.team=sellerId;cover.years=2;Data.market.Remove(replacement);
                }
                seller.roster[p.role]=replacement;
            }
            else seller.bench.Remove(id);
            Receive(p,q);ApplyClubFunds(sellerId,q.fee-coverFee);
            AddClubDeal(new NativeClubDeal{player=id,buyer=Data.club,seller=sellerId,year=Data.year,week=Data.week,
                fee=q.fee,wage=q.wage,role=p.role,reason=isStarter?"Selling club lined up cover":"Reserve transfer"});
            Save();
        }

        public IEnumerable<int> TransferListings=>Contracted.Where(i=>Data.players[i].transferListed);
        public void SetTransferListing(int id,bool listed)
        {
            Guard();
            if(!Contracted.Contains(id))throw new InvalidOperationException("Only a player on your roster can be transfer-listed");
            Data.players[id].transferListed=listed;
            // Publish the asking price, never a sale. The manager must accept any resulting bid.
            Save();
        }

        public int TransferAskingPrice(int id)
        {
            var p=Data.players[id];
            int price=TransferValue(p)*(Club.roster[p.role]==id?85:75)/100;
            if(!p.transferListed)return price;
            bool failedExtension=p.extensionRefusedYear==Data.year;
            return price*(failedExtension?20:p.years<=1?55:85)/100;
        }

        public RecruitQuote SaleOffer(int id)
        {
            if(id<0||id>=Data.players.Count||Data.players[id].team!=Data.club)
                return new RecruitQuote{source="Transfer market",reason="Only your contracted players can be offered"};
            var p=Data.players[id];
            bool starter=Club.roster[p.role]==id;
            if(!starter&&!Club.bench.Contains(id))
                return new RecruitQuote{source="Transfer market",reason="This player is not on your current roster"};
            if(p.extensionRefusedYear==Data.year&&!p.transferListed)
                return new RecruitQuote{source="Transfer market",reason="List the player for interested clubs to make a cut-price bid"};
            int reserve=starter?Club.bench.Where(i=>Data.players[i].role==p.role)
                .OrderByDescending(i=>Data.players[i].Overall).ThenBy(i=>i).DefaultIfEmpty(-1).First():-1;
            int price=TransferAskingPrice(id);
            // Buyer needs an actual role upgrade and room for the displaced starter.
            // Its spending and payroll ceiling reflects the club's standing, and the
            // player won't drop far below their level just because a starting spot exists.
            var buyer=Data.teams.Select((t,i)=>new{t,i})
                .Where(v=>v.i!=Data.club&&v.i<Seed.rows.Length&&v.t.bench.Count<5&&v.t.roster[p.role]>=0)
                .Select(v=>new{v.t,v.i,local=v.t.region==Club.region,
                    gain=p.Overall-Data.players[v.t.roster[p.role]].Overall,level=ClubPull(v.i)})
                .Where(v=>v.gain>=(v.local?2:6)&&(v.local||v.level>=Reputation-3)&&
                    v.level+8>=p.Overall&&price<=230000+Math.Max(0,v.level-68)*56500&&
                    p.salary<=Math.Max(150000,(v.level+8)*(v.level+8)*45)&&ClubCanBuy(v.i,price,p.salary))
                .OrderBy(v=>v.local?0:1).ThenBy(v=>v.gain)
                .ThenBy(v=>Hash("bid:"+Data.year+":"+Data.week+":"+id+":"+v.i)).FirstOrDefault();
            if(buyer==null)return new RecruitQuote{source="Transfer market",reason="No club has the need, budget and player fit for this deal"};
            string impact=!starter?"Starting five unchanged":reserve>=0
                ?Data.players[reserve].name+" takes the "+Roles[p.role]+" starting spot"
                :Roles[p.role]+" will be vacant. Fill the slot before playing.";
            return new RecruitQuote{fee=price,wage=p.salary,club=buyer.i,
                source=buyer.t.name,reason=impact,willing=true,affordable=true,starting=true,
                sellingStarter=starter,replacementId=reserve,leavesVacancy=starter&&reserve<0};
        }

        public void SellTransfer(int id,bool acceptVacancy=false)
        {
            Guard();
            var q=SaleOffer(id);
            if(!q.willing)throw new InvalidOperationException(q.reason);
            if(q.leavesVacancy&&!acceptVacancy)throw new InvalidOperationException(q.reason);
            var p=Data.players[id];var buyer=Data.teams[q.club];int old=buyer.roster[p.role];
            if(q.sellingStarter)
            {
                if(q.replacementId>=0)Club.bench.Remove(q.replacementId);
                Club.roster[p.role]=q.replacementId;
            }
            else Club.bench.Remove(id);
            buyer.bench.Add(old);buyer.roster[p.role]=id;
            p.team=q.club;p.years=2;Data.cash+=q.fee;ApplyClubFunds(q.club,-q.fee);
            AddClubDeal(new NativeClubDeal{player=id,buyer=q.club,seller=Data.club,year=Data.year,week=Data.week,
                fee=q.fee,wage=p.salary,role=p.role,upgrade=p.Overall-Data.players[old].Overall,reason="Starting role at "+buyer.tag});
            Save();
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
                Data.players[id].academyHomegrown=true;Data.youth.Add(id);Data.latestYouth.Add(id);
            }
        }

        public const int YouthIntakeCap=4;
        static readonly int[] YouthWindows={4,9}; // zero-based fixture weeks
        public int YouthIntakeUsed
        {
            get
            {
                if(Data.academyIntakeYear==Data.year)return Data.academyIntakeUsed;
                // Old saves had three opening players and two every third week.
                // Count arrivals even if already signed, sold or rerolled; never remove a player.
                int w=Math.Min(Data.week,Math.Max(0,Data.schedule.Count-1));
                return Math.Min(YouthIntakeCap,3+2*(w/3)+Data.scouted);
            }
        }
        void RecordYouthIntake(int count)
        {
            int used=YouthIntakeUsed;
            Data.academyIntakeYear=Data.year;Data.academyIntakeUsed=used+count;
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
            Data.academyIntakeYear=Data.year;Data.academyIntakeUsed=0;
            Data.rerolled=false;YouthBatch(2,Hash("opening-youth:"+Data.year)%5);RecordYouthIntake(2);
        }

        void RecruitmentWeek()
        {
            if(Data.stage!="Regional"||Data.week<=0||Data.week>=Data.schedule.Count)return;
            int window=Array.IndexOf(YouthWindows,Data.week);
            if(window<0||YouthIntakeUsed>=3+window)return;
            YouthBatch(1,(Data.year+window*2)%5);RecordYouthIntake(1);
        }

        public int NextYouthWeek
        {
            get
            {
                if(Data.stage!="Regional")return -1;
                for(int i=0;i<YouthWindows.Length;i++)
                {
                    int next=YouthWindows[i];
                    if(next>Data.week&&next<Data.schedule.Count&&YouthIntakeUsed<3+i)return next+1;
                }
                return -1;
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

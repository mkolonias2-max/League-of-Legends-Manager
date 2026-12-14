extends RefCounted

# A staff contract is a signing fee followed by weekly pay while employed.
# Candidates use their own calendar so opening this screen never rolls the match.
const ROLES = ["Head coach","Development coach","Analyst","Scout","PR","Assistant GM","Mascot","Vendor girls"]
const HEAD=0
const TRAINER=1
const ANALYST=2
const SCOUT=3
const PR=4
const GM=5
const MASCOT=6
const VENDORS=7
const BASE=[3100,2650,2150,1850,2600,1700,1380,2750]
const ICONS=["crown","graduation-cap","chart-column","search","sparkles","book-open","shield","coins"]
const FIRST=["Lina","Nico","Elio","Naomi","Elena","Jonas","Jun","Sami","Asha","Theo","Mina","Luca","Rin","Omar","Jae","Iris","Kian","Lena","Amir","Sora","Felix","Hana","Dario","Elif"]
const LAST=["Vega","Kim","Costa","Sato","Georgiou","Huang","Park","Kaya","Ivanov","Kato","Vale","Lyra","Kwon","Chen","Mora","Lee","Ruiz","Lim","Rao","Lin","Dias","Silva","Mei","Tan"]
const MASKS=["Nori the Fox","Pepper the Lynx","Bibi the Ray","Orbit the Owl","Echo the Otter","Pip the Finch","Kiko the Cub","Rumi the Moth"]
const CREWS=["Ayla & Nia","Yuna & Iris","Léa & Eva","Mei & Sun","Mia & Aki","Zoe & Lia","Eleni & Anna","Noor & Maya"]
const ABOUT=[
	"Raises Teamfighting and Decision Making for all five starters on match day.",
	"Adds to each player’s weekly chance of improving their training focus.",
	"Reveals the rival plan before drafting and boosts Objective Control and Warding.",
	"Finds extra academy prospects. The season limit follows your club when scouts change.",
	"Wins sponsorship money every week, even when your club has no fixture.",
	"Negotiates lower signing fees and contract extensions. Player salaries stay the same.",
	"Boosts Mental on match day and draws more fans to the concession stands.",
	"The concessions crew earns sales each match, plus 25% on wins and a mascot bonus."
]
const TIERS=["Local","Regional","Elite"]

static func candidate(data:Dictionary,role:int,rank:int)->Dictionary:
	var season:=int(data.year)-2026
	var offset:=int(data.club)*5+season*7
	var k:=role*3+rank
	var title:=str(FIRST[posmod(k+offset,24)])+" "+str(LAST[posmod(k*7+offset*3+season,24)])
	if role==MASCOT: title=MASKS[posmod(offset+rank,8)]
	if role==VENDORS: title=CREWS[posmod(offset+rank,8)]
	var wage:int=int(BASE[role])*[1,2,4][rank]
	var fee:int=int(wage)*[4,5,6][rank]
	if role==SCOUT: fee*=2
	return {"name":title,"rank":rank,"wage":wage,"fee":fee}

static func valid(data:Dictionary)->bool:
	var staff=data.get("staff",{})
	if not staff is Dictionary: return false
	for key in staff:
		if key not in ROLES: return false
		var m=staff[key]
		if not m is Dictionary or not m.get("name") is String: return false
		for k in ["rank","wage","fee"]:
			if typeof(m.get(k)) not in [TYPE_FLOAT,TYPE_INT] or int(m[k])!=m[k] or m[k]<0: return false
		if m.rank>2: return false
		var offer:=candidate(data,ROLES.find(key),int(m.rank))
		if offer.wage!=m.wage or offer.fee!=m.fee: return false
	var extra=data.get("scouted",[])
	if not extra is Array or extra.size()>3: return false
	for id in extra:
		if typeof(id) not in [TYPE_FLOAT,TYPE_INT] or id<0 or int(id)!=id or id>=data.players.size(): return false
	return true

static func member(data:Dictionary,role:int)->Dictionary:
	return data.get("staff",{}).get(ROLES[role],{})

static func strength(data:Dictionary,role:int)->int:
	return int(member(data,role).get("rank",-1))+1

static func perk(role:int,level:int)->int:
	if level<1: return 0
	return int([[2,4,6],[5,10,16],[3,6,9],[1,2,3],[5700,10400,18000],[12,24,40],[3,6,10],[7200,13400,22600]][role][level-1])

static func effect(data:Dictionary,role:int)->int:
	return perk(role,strength(data,role))

static func benefit(role:int,level:int)->String:
	var n:=perk(role,level)
	match role:
		HEAD: return "+%d to two ratings"%n
		TRAINER: return "+%d percentage points"%n
		ANALYST: return "Plan intel  ·  +%d vision"%n
		SCOUT: return "%d extra prospect%s / season"%[n,"" if n==1 else "s"]
		PR: return "+$%.1fk / week"%(n/1000.0)
		GM: return "%d%% off fees"%n
		MASCOT: return "+%d Mental  ·  +%d%% sales"%[n,level*5]
		_: return "$%.1fk / match base"%(n/1000.0)

static func pay(data:Dictionary)->int:
	var total:=0
	for m in data.get("staff",{}).values(): total+=int(m.wage)
	return total

static func sales(data:Dictionary,won:bool)->int:
	return roundi(effect(data,VENDORS)*(1.25 if won else 1.0)*(1.0+.05*strength(data,MASCOT)))

static func discounted(data:Dictionary,amount:int)->int:
	return roundi(amount*(1.0-.01*effect(data,GM)))

static func prep(data:Dictionary,lineup:Array):
	# Lineup is a deep copy. A match bonus must never raise a permanent rating.
	for p in lineup:
		for key in ["Teamfighting","Decision Making","Objective Control","Warding","Mental"]:
			if not p.ratings.has(key): continue
			var job:=HEAD if key in ["Teamfighting","Decision Making"] else (MASCOT if key=="Mental" else ANALYST)
			p.ratings[key]=mini(99,int(p.ratings[key])+effect(data,job))

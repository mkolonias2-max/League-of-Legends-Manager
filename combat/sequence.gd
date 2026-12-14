extends RefCounted

# A fight is a short, deterministic combat log. Indices 0–4 are blue,
# 5–9 are red, 10 is the neutral objective. Times are impact times.
const Champions=preload("res://champions.gd")
const GROUPS={
	"fire":"Annie|Brand|Ornn|Shyvana|Smolder|Rumble|Milio|Ziggs|Corki|Gangplank|Kled|Aurelion Sol",
	"ice":"Anivia|Ashe|Braum|Lissandra|Nunu & Willump|Sejuani|Trundle",
	"beam":"Lux|Vel'Koz|Viktor|Xerath|Senna|Lucian|Jayce|Heimerdinger|Leona|Mel|Aphelios",
	"storm":"Volibear|Kennen|Zeri|Blitzcrank|Ryze|Vi|Ezreal|Ekko|Zilean|Zoe",
	"tide":"Nami|Nilah|Fizz|Illaoi|Tahm Kench|Pyke|Nautilus|Aurora|Gragas",
	"bloom":"Zyra|Neeko|Ivern|Maokai|Teemo|Cassiopeia|Twitch|Singed|Lillia|Kog'Maw|Renata Glasc|Zac|Elise",
	"void":"Malzahar|Veigar|Syndra|Morgana|Vex|Kai'Sa|Bel'Veth|Kassadin|Karthus|Kha'Zix|Cho'Gath|Rek'Sai|Nocturne|Fiddlesticks|Swain|Vladimir|Thresh|Viego|Kayn",
	"sun":"Azir|Kayle|Aatrox|Bard|Garen|Nasus|Pantheon|Renekton|Sivir|Rell|K'Sante|Galio|Taric",
	"wind":"Janna|Yasuo|Yone|Qiyana|Riven|Taliyah|Quinn|Wukong|Xayah|Rakan|Yunara|Lee Sin|Jhin",
	"star":"Ahri|Soraka|Seraphine|Sona|Lulu|Karma|Yuumi|Diana|Gwen|Kindred|LeBlanc|Hwei|Orianna|Twisted Fate|Shen"
}
const SPELLS={
	"fire":["Flare rush","Cinder storm","Wildfire"],
	"ice":["Frostbite","Glacial spires","Deep freeze"],
	"beam":["Light pulse","Prism lance","Solar laser"],
	"storm":["Surge","Chain lightning","Thunderhead"],
	"void":["Nightfall","Gravity well","Dark eclipse"],
	"bloom":["Briar sting","Thorn garden","Venom bloom"],
	"wind":["Crosswind","Gale arc","Cyclone"],
	"tide":["Riptide","Whirlpool","Tidal surge"],
	"sun":["Sunburst","Solar crest","Daybreak"],
	"star":["Starfall","Astral pulse","Supernova"],
	"cut":["Rush","Crescent arc","Final strike"],
	"volley":["Swift shot","Star volley","Piercing rain"],
	"guard":["Ward","Aegis","Sanctuary"],
	"heal":["Mend","Vital pulse","Renewal"]
}
const PALETTE={
	"fire":Color("#ff7127"), "ice":Color("#68dbff"), "beam":Color("#ff5fbd"),
	"storm":Color("#889bff"), "void":Color("#bc6dff"), "bloom":Color("#8ceb61"),
	"wind":Color("#86ffda"), "tide":Color("#22c6ef"), "sun":Color("#ffbe43"),
	"star":Color("#fb8edf"), "cut":Color("#ff9d67"), "volley":Color("#ffe397"),
	"guard":Color("#66deff"), "heal":Color("#53ffb6"), "smite":Color("#ffe966")
}
const BOSS=10
const TOTAL=11
static var affinity:Dictionary={}

static func _static_init():
	for key in GROUPS:
		for pick in GROUPS[key].split("|"):
			if not affinity.has(pick): affinity[pick]=key

static func element(p:Dictionary)->String:
	var kind:int=Champions.style_id(int(p.role),str(p.champion))
	return affinity.get(p.champion,["sun","cut","cut","cut","void","volley","volley","star"][kind])

static func max_hp(units:Array,kind:String)->Array:
	var hp:Array=[]
	for p in units:
		var style:int=Champions.style_id(int(p.role),str(p.champion))
		hp.append([2420,2110,1970,1680,1760,1650,1580,1620][style])
	hp.append(11800 if kind=="baron" else 7600)
	return hp

static func action(casts:Array,t:float,source:int,target:int,fx:String,title:String,value:int,finish:bool=false):
	casts.append({"hit":t,"src":source,"dst":target,"fx":fx,"title":title,"amount":value,"ko":finish})

static func cast(casts:Array,units:Array,t:float,src:int,dst:int,round_id:int,damage:int,ko:bool=false):
	var fx:=element(units[src])
	action(casts,t,src,dst,fx,SPELLS[fx][round_id],damage,ko)

# Existing v0.2 matches have full scoreboard snapshots but no kill ledger.
# Preserve their totals, deriving any omitted pairs from the stat changes.
static func legacy(frame:Dictionary,prev:Dictionary)->Array:
	var events:Array=[]
	for side in range(2):
		var sources:Array=[]
		var targets:Array=[]
		for role in range(5):
			var a:Dictionary=frame.players[side][role]
			var b:Dictionary=frame.players[1-side][role]
			for i in range(int(a.kills)-int(prev.players[side][role].kills)): sources.append(5*side+role)
			for i in range(int(b.deaths)-int(prev.players[1-side][role].deaths)): targets.append(5*(1-side)+role)
		for i in range(mini(sources.size(),targets.size())): events.append([sources[i],targets[i],[]])
	return events

static func build(frame:Dictionary,prev:Dictionary)->Dictionary:
	# The final minute can contain a fight or an objective just before the Nexus falls.
	var meta:Dictionary=frame.get("encounter",frame)
	var kind:String=meta.kind
	if kind not in ["dragon","baron","fight"]: return {}
	var units:Array=frame.players[0]+frame.players[1]
	var winner:int=int(meta.side)
	var first:int=winner*5
	var objective:=kind!="fight"
	var kills:Array=meta.eliminations if meta.has("eliminations") else legacy(frame,prev)
	var seed_value:int=int(frame.time)/60+int(frame.kills[0])*5+int(frame.kills[1])*9
	var order:Array=[0,5,6,1,2,7,8,3,4,9]
	# Change the first wave and targeting with the fixture, independent of
	# how often a replay is opened. Supports stay early enough to peel.
	var setup:=RandomNumberGenerator.new()
	setup.seed=seed_value*7457+int(units[0].id)*101+int(units[5].id)
	for i in range(9,0,-1):
		var next:=setup.randi_range(0,i)
		var prev_index:int=order[next]
		order[next]=order[i]
		order[i]=prev_index
	for support in [4,9]:
		var place:=order.find(support)
		if place>7:
			var early:=setup.randi_range(0,5)
			while order[early] in [4,9]: early=(early+1)%6
			order[place]=order[early]
			order[early]=support
	var casts:Array=[]
	var hp:=max_hp(units,kind)
	var offset:int=seed_value%5
	var victim:int=int(kills[0][1]) if kills.size() else (1-winner)*5+offset
	# Both formations engage. The side contesting an objective can take the lead.
	for i in range(10):
		var source:int=order[i]
		var side:=int(source/5)
		var target:int=5*(1-side)+(source%5+offset)%5
		if objective and (source%5 in [1,3] or source%5==2 and side==winner):
			target=BOSS
		elif side==winner and i%3==0: target=victim
		var amount:=int(hp[BOSS]*.084) if target==BOSS else 165+(source*39+seed_value)%133
		cast(casts,units,1.32+i*.34,source,target,0,amount)
	if objective:
		var breath_target:int=(1-winner)*5 if seed_value%2==0 else first
		action(casts,2.50,BOSS,breath_target,"fire" if kind=="dragon" else "void","Furnace breath" if kind=="dragon" else "Abyss pulse",352)
		action(casts,4.35,BOSS,first+1,"fire" if kind=="dragon" else "storm","Molten wake" if kind=="dragon" else "Deep current",417)
	for side in range(2):
		var ally:int=side*5+4
		var style:=Champions.style_id(4,units[ally].champion)
		var friend:int=victim if int(victim/5)==side else side*5+3
		if style in [0,7]:
			var heal:=style==7
			action(casts,4.45+side*.39,ally,friend,"heal" if heal else "guard","Vital pulse" if heal else "Aegis",-305)
		else:
			cast(casts,units,4.45+side*.39,ally,(1-side)*5+1,1,271)
		cast(casts,units,5.25+side*.38,side*5+2,BOSS if objective else (1-side)*5+3,1,int(hp[BOSS]*.116) if objective else 405)
		cast(casts,units,5.98+side*.28,side*5+3,BOSS if objective else (1-side)*5+offset,1,int(hp[BOSS]*.101) if objective else 337)
	var time:float=6.57
	for kill in kills:
		var src:=int(kill[0])
		var dst:=int(kill[1])
		if kill.size()>2 and not kill[2].is_empty():
			var assist:=int(kill[2][0])
			cast(casts,units,time,assist,dst,1,394)
		time+=.59
		cast(casts,units,time,src,dst,2,0,true)
		time+=.78
	if objective:
		cast(casts,units,time,first+3,BOSS,2,int(hp[BOSS]*.059))
		time+=.72
		action(casts,time,first+1,BOSS,"smite","Smite",0,true)
	casts.sort_custom(func(a,b): return a.hit<b.hit)
	# Resolve HP once. No part of playback changes the scoreboard or calls RNG.
	var health:=hp.duplicate()
	for c in casts:
		var dst:int=c.dst
		var before:int=health[dst]
		if int(c.amount)<0:
			# Heal or ward the most exposed ally if the first choice is healthy.
			var first_ally:=int(c.src/5)*5
			for i in range(first_ally,first_ally+5):
				if int(hp[i])-int(health[i])>int(hp[dst])-int(health[dst]): dst=i
			c.dst=dst
			before=health[dst]
		c.amount=before if c.ko else clampi(c.amount,before-int(hp[dst]),maxi(0,before-1))
		health[dst]-=int(c.amount)
		c.after=health[dst]
		c.duration=.84 if c.fx in ["beam","storm","smite","guard","heal"] else .72
	return {"kind":kind,"side":winner,"lane":int(meta.lane),"time":int(frame.time),"units":units,
		"casts":casts,"hp":hp,"duration":float(casts.back().hit)+1.85,"kills":kills}

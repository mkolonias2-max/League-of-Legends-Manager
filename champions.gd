extends RefCounted

# Names only. Position assignments and the eight playstyles are our game model.
const STYLES = ["Vanguard","Fighter","Duelist","Assassin","Control","Poke","Carry","Enchanter"]
const HINTS = [
	"Frontline and initiation for grouped fights",
	"Strong early skirmishes and invades",
	"Side lane pressure and split pushing",
	"Picks and roams before teams group",
	"Zone control around dragons and Baron",
	"Early lane pressure and ranged sieges",
	"More damage and impact after 22 minutes",
	"Protects carries and sustains teamfights"
]
const COUNT=116
const PICKS = [
	[ # Top
		"Cho'Gath|Dr. Mundo|Gragas|Malphite|Maokai|Poppy|Shen|Sion|Zac",
		"Aatrox|Darius|Garen|Mordekaiser|Olaf|Pantheon|Renekton|Riven|Shyvana|Singed|Udyr|Urgot|Volibear|Warwick|Wukong",
		"Fiora|Irelia|Jax|Nasus|Trundle|Tryndamere|Yorick",
		"Akali|Rengar",
		"Kennen|Rumble|Ryze|Swain",
		"Jayce|Nidalee|Quinn|Teemo",
		"Gangplank|Kayle|Vayne|Vladimir",
		""
	],
	[ # Jungle
		"Amumu|Cho'Gath|Dr. Mundo|Gragas|Jarvan IV|Maokai|Nautilus|Nunu|Poppy|Rammus|Sejuani|Skarner|Zac",
		"Aatrox|Diana|Hecarim|Lee Sin|Olaf|Pantheon|Udyr|Vi|Volibear|Warwick|Wukong|Xin Zhao",
		"Jax|Master Yi|Shyvana|Trundle",
		"Elise|Evelynn|Kha'Zix|Nocturne|Rengar|Shaco|Talon|Zed",
		"Brand|Fiddlesticks|Zyra",
		"Nidalee",
		"Graves|Karthus",
		""
	],
	[ # Mid
		"Galio|Gragas|Malphite",
		"Diana|Pantheon",
		"Irelia",
		"Ahri|Akali|Fizz|Kassadin|Katarina|Kha'Zix|LeBlanc|Talon|Zed",
		"Anivia|Annie|Brand|Cassiopeia|Heimerdinger|Karthus|Lissandra|Malzahar|Morgana|Orianna|Ryze|Swain|Syndra|Twisted Fate|Veigar|Viktor|Zyra",
		"Jayce|Lux|Nidalee|Varus|Xerath|Ziggs",
		"Corki|Ezreal|Lucian|Tristana|Vladimir",
		"Karma|Zilean"
	],
	[ # ADC
		"",
		"Draven|Graves|Lucian|Quinn",
		"",
		"",
		"Swain|Veigar",
		"Ashe|Caitlyn|Corki|Ezreal|Kennen|Miss Fortune|Urgot|Varus|Ziggs",
		"Jinx|Kog'Maw|Sivir|Tristana|Twitch|Vayne",
		""
	],
	[ # Support
		"Alistar|Blitzcrank|Leona|Maokai|Nautilus|Nunu|Poppy|Shen|Taric|Thresh",
		"Pantheon",
		"",
		"Shaco",
		"Annie|Brand|Fiddlesticks|Galio|Morgana|Swain|Zyra",
		"Ashe|Heimerdinger|Lux|Xerath",
		"",
		"Janna|Karma|Lulu|Nami|Sona|Soraka|Zilean"
	]
]
const SIGNATURES = {"Faker":"Zed","Chovy":"Ahri","Bin":"Jax","Canyon":"Nidalee","Ruler":"Vayne","Caps":"Orianna","Keria":"Thresh","Zeus":"Jayce","Gumayusi":"Varus","Oner":"Lee Sin","Viper":"Caitlyn","Kiin":"Renekton"}
static var pools:Array=[]
static var profiles:Array=[]

static func _static_init():
	for groups in PICKS:
		var tags:Dictionary={}
		for i in range(groups.size()):
			for champion in str(groups[i]).split("|",false):
				tags[champion]=i
		var choices:Array=tags.keys()
		choices.sort()
		pools.append(choices)
		profiles.append(tags)

static func preferred(role:int,player_name:String)->String:
	var preferred_pick:String=SIGNATURES.get(player_name,"")
	if profiles[role].has(preferred_pick):
		return preferred_pick
	var choices:Array=pools[role]
	return choices[player_name.hash()%choices.size()]

static func style_id(role:int,pick:String)->int:
	return profiles[role].get(pick,4)

static func style(role:int,pick:String)->String:
	return STYLES[style_id(role,pick)]

static func next_free(role:int,preferred_pick:String,used:Dictionary,offset:int)->String:
	if profiles[role].has(preferred_pick) and not used.has(preferred_pick):
		return preferred_pick
	var pool:Array=pools[role]
	for i in range(pool.size()):
		var pick:String=pool[(offset+i)%pool.size()]
		if not used.has(pick):
			return pick
	return ""

# Applied once per side, before the match loop. The draft stays fixed during replay.
static func modifiers(picks:Array,plan:int)->Dictionary:
	var mods={"early":0.0,"late":0.0,"fight":0.0,"objectives":0.0,"split":0.0,"lanes":[0.0,0.0,0.0],"jungle":0.0}
	var carry:=false
	var protection:=false
	for role in range(5):
		var kind:=style_id(role,picks[role].champion)
		var pressure:=0.0
		match kind:
			0:
				mods.fight+=1.35
				pressure=-1.5
				protection=true
			1:
				mods.early+=1.4
				mods.late-=0.5
				pressure=2.0
			2:
				mods.split+=2.4 if plan==4 else 1.0
				mods.fight-=0.5
				pressure=3.0
			3:
				mods.early+=1.5
				mods.fight-=0.6
				if role==1 or role==2: mods.jungle+=1.5
			4:
				mods.objectives+=1.8 if plan==3 else 1.1
				mods.fight+=0.5
			5:
				pressure=4.0
				mods.late-=0.5
			6:
				mods.late+=2.4 if plan==2 else 1.9
				mods.early-=1.0
				carry=true
			7:
				mods.fight+=0.8
				mods.late+=0.9
				pressure=-2.0
				protection=true
		if role==1:
			mods.jungle+=pressure
		else:
			mods.lanes[0 if role==0 else (1 if role==2 else 2)]+=pressure
	if carry and protection:
		mods.late+=1.6 if plan==5 else 0.6
	return mods

# Plan preferences use STYLES order. We score each legal pick independently, then
# reserve it across both teams. Use a private seed so viewing a lineup is free.
const PLAN_BIAS=[
	[3,2,1,1,3,2,3,2],
	[1,6,2,5,0,4,-2,0],
	[3,0,1,-1,3,-1,6,4],
	[4,2,0,0,6,1,2,2],
	[0,2,5,2,2,3,2,1],
	[5,0,0,0,3,0,5,6],
	[2,3,1,3,4,2,1,2]
]
const SKILLS=["Teamfighting","Mechanics","Decision Making","Adaptability","Communication","Consistency","Champion Pool","Mental"]

static func draft(lineup:Array,opponents:Array,plan:int,seed_value:int,used:Dictionary,previous:Array=[])->Array:
	var roll:=RandomNumberGenerator.new()
	roll.seed=seed_value
	var picks:Array=["","","","",""]
	var composition:Dictionary={}
	for role in [0,3,1,2,4]:
		var starter:Dictionary=lineup[role]
		var rival:Dictionary=opponents[role]
		var pressure:bool=float(rival.ratings.Mechanics)>float(starter.ratings.Mechanics)+4.0
		var best:float=-INF
		for option in pools[role]:
			if used.has(option): continue
			var kind:=style_id(role,option)
			var score:float=roll.randf_range(0,7)+float(PLAN_BIAS[plan][kind])
			score+=clampf((float(starter.ratings[SKILLS[kind]])-75.0)*.10,-2.0,2.0)
			if option==starter.champion: score+=1.2
			if option in previous: score-=30
			if pressure and kind in [0,4,5]: score+=1.6
			if composition.has(kind): score-=1.5
			if plan==4 and role==0 and kind==2: score+=12
			if plan==6 and role==2 and kind in [3,4,5]: score+=6
			if plan==5 and role==3 and kind==6: score+=9
			if role==4 and not composition.has(0) and kind in [0,7]: score+=6
			if score>best:
				best=score
				picks[role]=option
		used[picks[role]]=true
		composition[style_id(role,picks[role])]=true
	return picks

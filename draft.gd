extends RefCounted

# A transcript is the source of truth. The same turn function drives previews,
# real-time play and instant results. A draft object never owns the career RNG.
const C=preload("res://champions.gd")
const ORDER=[0,1,0,1,0,1, 0,1,1,0,0,1, 1,0,1,0, 1,0,0,1]
const PRIORITY=[0,3,1,2,4]
const COUNT=20
var lineups:Array
var plans:Array
var previous:Array
var seed_value:int
var first:int
var moves:Array=[]
var used:Dictionary={}
var picks:Array=[["","","","",""],["","","","",""]]
var bans:Array=[[],[]]

func _init(teams:Array,strategies:Array,past:Array,seed_number:int,lead:int):
	lineups=teams
	plans=strategies
	previous=past
	seed_value=seed_number
	first=lead

static func banning(i:int)->bool:
	return i<6 or (i>=12 and i<16)

func complete()->bool:
	return moves.size()>=COUNT

func side()->int:
	return -1 if complete() else (int(ORDER[moves.size()])^first)

func is_ban()->bool:
	return not complete() and banning(moves.size())

func available(role:int)->bool:
	return not complete() and role in range(5) and (is_ban() or picks[side()][role]=="")

func legal(role:int,pick:String)->bool:
	return available(role) and C.profiles[role].has(pick) and not used.has(pick)

func lock(role:int,pick:String)->bool:
	if not legal(role,pick): return false
	var who:=side()
	var ban:=is_ban()
	if ban: bans[who].append(pick)
	else: picks[who][role]=pick
	used[pick]=true
	moves.append({"side":who,"role":role,"champion":pick,"ban":ban})
	return true

func replay(actions:Array)->bool:
	for a in actions:
		if not a is Dictionary or typeof(a.get("role")) not in [TYPE_INT,TYPE_FLOAT]: return false
		if not a.get("champion") is String or a.get("side")!=side() or a.get("ban")!=is_ban(): return false
		if a.role!=int(a.role) or not lock(int(a.role),a.champion): return false
	return true

func suggest()->Dictionary:
	if complete(): return {}
	var who:=side()
	var enemy:=1-who
	var random:=RandomNumberGenerator.new()
	random.seed=seed_value*37+moves.size()*8191
	var best:float=-INF
	var choice:Dictionary={}
	if is_ban():
		# Deny a comfort pick, a recently shown champion or a strong lane.
		for role in range(5):
			if picks[enemy][role]!="": continue
			var target:Dictionary=lineups[enemy][role]
			var edge:float=(float(target.ratings.Mechanics)-70.0)*.12
			for option in C.pools[role]:
				if used.has(option): continue
				var score:float=random.randf_range(0,7)+edge
				if option==target.champion: score+=3.8
				if option in previous[enemy]: score+=3.1
				if option==lineups[who][role].champion: score-=3.5
				if score>best:
					best=score
					choice={"role":role,"champion":option}
		return choice
	var composition:Dictionary={}
	for i in range(5):
		if picks[who][i]!="": composition[C.style_id(i,picks[who][i])]=true
	var plan:int=plans[who]
	for role in PRIORITY:
		if not available(role): continue
		var starter:Dictionary=lineups[who][role]
		var rival:Dictionary=lineups[enemy][role]
		var pressure:bool=float(rival.ratings.Mechanics)>float(starter.ratings.Mechanics)+4.0
		for option in C.pools[role]:
			if used.has(option): continue
			var kind:=C.style_id(role,option)
			var score:float=random.randf_range(0,7)+float(C.PLAN_BIAS[plan][kind])
			score+=clampf((float(starter.ratings[C.SKILLS[kind]])-75.0)*.10,-2.0,2.0)
			if option==starter.champion: score+=1.2
			if option in previous[who]: score-=30
			if pressure and kind in [0,4,5]: score+=1.6
			if composition.has(kind): score-=1.5
			if plan==4 and role==0 and kind==2: score+=12
			if plan==6 and role==2 and kind in [3,4,5]: score+=6
			if plan==5 and role==3 and kind==6: score+=9
			if role==4 and not composition.has(0) and kind in [0,7]: score+=6
			if score>best:
				best=score
				choice={"role":role,"champion":option}
		break
	return choice

func advance()->bool:
	var action:=suggest()
	return not action.is_empty() and lock(action.role,action.champion)

func finish()->bool:
	while not complete():
		if not advance(): return false
	return true

func previous_own()->int:
	for i in range(moves.size()-1,-1,-1):
		if moves[i].side==0: return i
	return -1

func undo()->bool:
	var index:=previous_own()
	if index<0: return false
	var actions:=moves.slice(0,index)
	moves=[]
	used={}
	picks=[["","","","",""],["","","","",""]]
	bans=[[],[]]
	return replay(actions)

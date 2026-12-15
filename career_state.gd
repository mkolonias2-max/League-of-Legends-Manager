extends Node

const SKILL_NAMES = ["Long Potting","Break-Building Efficiency","Cue Ball Control","Positional Recovery","Cue Action","Cue Ball Effects Strength","Rest Play / Bridging","Defense & Escape","Shot Selection","Tempo Control","Endgame (Colours)"]
const SAVE_PATH = "user://career_v1.json"
const Roster = preload("res://real_roster.gd")
const Origins = preload("res://origins.gd")
const ROUND_NAMES = ["Last 128","Last 64","Last 32","Last 16","Quarter-final","Semi-final","Final"]
const POINTS = [360,600,1000,1600,2500,4000,6000,10000]
const PLANS=["Adaptive","Entertainer","Grinder","Break Builder","Counterattacker","Percentage Player","Snooker Specialist"]
const COACHES=["None","Technique","Break building","Tactics","Mental game"]
const AGENTS=["Self-managed","Independent agent","Elite agency"]
const FACILITIES=["Local club","Dedicated practice room","Elite academy"]
# Official 2026/27 event roster; compressed game dates, estimated prize tables.
const CALENDAR = [
	{"name":"Championship League (Ranking)","start":1,"duration":2,"kind":"Ranking","field":128,"entry":"open","prize":33000,"formats":[5,5,5,5,5,5,5],"major":false},
	{"name":"Shanghai Masters","start":3,"duration":1,"kind":"Invitational","field":24,"entry":"world","prize":210000,"formats":[11,11,11,11,11,19,21],"major":false},
	{"name":"China Open","start":4,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":250000,"formats":[9,9,9,9,9,19,19],"major":false},
	{"name":"Wuhan Open","start":5,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":140000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"British Open","start":6,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,19],"major":false},
	{"name":"English Open","start":7,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"Shenzhen Open","start":8,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":177000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Northern Ireland Open","start":9,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"International Championship","start":10,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":175000,"formats":[11,11,11,11,11,17,19],"major":false},
	{"name":"Champion of Champions","start":11,"duration":1,"kind":"Invitational","field":16,"entry":"champions","prize":150000,"formats":[7,7,7,7,11,11,19],"major":false},
	{"name":"UK Championship","start":12,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":312500,"formats":[11,11,11,11,11,11,19],"major":true},
	{"name":"Shoot Out","start":13,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":50000,"formats":[1,1,1,1,1,1,1],"major":false},
	{"name":"Scottish Open","start":14,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"Championship League (Invitational)","start":15,"duration":1,"kind":"Invitational","field":25,"entry":"world","prize":33000,"formats":[5,5,5,5,5,5,5],"major":false},
	{"name":"Masters","start":16,"duration":1,"kind":"Invitational","field":16,"entry":"world","prize":350000,"formats":[11,11,11,11,11,11,19],"major":true},
	{"name":"German Masters","start":17,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Welsh Open","start":18,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"World Grand Prix","start":19,"duration":1,"kind":"Ranking","field":32,"entry":"season","prize":180000,"formats":[7,7,7,7,9,11,19],"major":false},
	{"name":"Players Championship","start":20,"duration":1,"kind":"Ranking","field":16,"entry":"season","prize":150000,"formats":[11,11,11,11,11,11,19],"major":false},
	{"name":"World Open","start":21,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":175000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Tour Championship","start":22,"duration":1,"kind":"Ranking","field":12,"entry":"season","prize":150000,"formats":[19,19,19,19,19,19,19],"major":false},
	{"name":"World Championship","start":23,"duration":3,"kind":"Ranking","field":128,"entry":"open","prize":625000,"formats":[19,19,19,19,25,33,35],"major":true},
	{"name":"World Seniors Championship","start":26,"duration":1,"kind":"Seniors","field":24,"entry":"seniors","prize":50000,"formats":[7,7,7,7,7,9,9],"major":false}]
var data: Dictionary = {}
var rng = RandomNumberGenerator.new()
var match_requested = false
var slot = 1
var menu_seen = false
var origin_draft:Dictionary={}
var watch_request:Dictionary={}


func _ready():
	rng.randomize()
	load_career()

func exists() -> bool:
	return data.has("players") and data.has("turn")

func slot_path(n: int) -> String:
	return SAVE_PATH if n==1 else "user://career_slot_%d.json" % n

func slot_data(n: int) -> Dictionary:
	var path = slot_path(n)
	for candidate in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate): continue
		var f = FileAccess.open(candidate,FileAccess.READ)
		if f==null: continue
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary and parsed.has("players") and parsed.has("turn"): return parsed
	return {}

func select_slot(n: int):
	slot=n
	match_requested=false
	watch_request={}
	load_career()
	origin_draft=origin_slot(n)

func load_career():
	data=slot_data(slot)
	if data.is_empty(): return
	if not data.has("earnings"): data["earnings"]=0
	if not data.has("champions"): data["champions"]=[]
	if not data.has("skill_scale"):
		for p in data.players:
			for i in range(11): p.skills[i]=int(p.skills[i])*5
		data["skill_scale"]=100
	# Preserve existing career identities and historical results on migration.
	ensure_training()
	if data.has("rng_state"): rng.state=int(str(data.rng_state))
	ensure_longevity()
	ensure_q_school()
	ensure_career_systems()

func save_career():
	if not exists(): return
	data["rng_state"]=str(rng.state)
	var path=slot_path(slot)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: return
	file.store_string(JSON.stringify(data))
	file.close()
	var absolute=ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak"): DirAccess.remove_absolute(absolute+".bak")
		DirAccess.rename_absolute(absolute,absolute+".bak")
	DirAccess.rename_absolute(absolute+".tmp",absolute)

func ensure_training():
	if not data.has("training_focus"): data["training_focus"]=[-1,-1]
	if not data.has("training_log"): data["training_log"]=[]
	if not data.has("match_snapshot"): data["match_snapshot"]={}

func set_training(week: int,skill: int):
	ensure_training()
	data.training_focus[week]=skill
	save_career()

func train_fortnight():
	ensure_training()
	data["last_training"]={"turn":int(data.turn),"weeks":[]}
	for week in range(2):
		var skill=int(data.training_focus[week])
		if is_retired(0) or skill<0 or skill>=11:
			data.last_training.weeks.append({"week":week+1,"text":"Retired — no training" if is_retired(0) else "No training selected","gain":0})
			continue
		var level=int(player(0).skills[skill])
		var chance=training_chance(0,skill)
		var gain=1 if level<100 and rng.randf()<chance else 0
		player(0).skills[skill]=mini(100,level+gain)
		if gain>0 and level>=94: add_news("%s makes a breakthrough in %s." % [player(0).name,SKILL_NAMES[skill]])
		var report="%s: %d → %d" % [SKILL_NAMES[skill],level,level+gain] if gain>0 else SKILL_NAMES[skill]+(": at maximum" if level>=100 else ": no improvement")
		data.training_log.append({"turn":int(data.turn),"week":week+1,"text":report})
		data.last_training.weeks.append({"week":week+1,"skill":skill,"before":level,"after":level+gain,"gain":gain,"text":report})
	while data.training_log.size()>104: data.training_log.pop_front()

func create_player(player_name: String, ratings: Array, through_q_school:bool=false,start_age:int=17,origin:Dictionary={}):
	data = {"version":1,"skill_scale":100,"turn":1,"players":[],"ledger":[],"events_done":{},"event":{},"history":[],"wins":0,"losses":0,"earnings":0,"champions":[]}
	data.players.append({"id":0,"name":player_name,"age":maxi(16,start_age),"skills":ratings.duplicate()})
	for i in range(Roster.NAMES.size()):
		var baseline=clampf(91.0-float(i)*0.25,59.0,94.0)
		var skills: Array=[]
		for k in range(11): skills.append(clampi(roundi(rng.randfn(baseline,5.5)),35,99))
		var n: String=Roster.NAMES[i]
		if Roster.PROFILES.has(n): skills=Roster.PROFILES[n].duplicate()
		data.players.append({"id":i+1,"name":n,"age":Roster.AGES[i],"skills":skills})
		var historical=maxi(500,roundi(105000.0*pow(1.0-float(i+1)/129.0,2.1))+500)
		for j in range(8):
			data.ledger.append({"id":i+1,"points":int(historical/8),"turn":-rng.randi_range(0,51)})
	ensure_training()
	ensure_longevity()
	ensure_q_school()
	player(0)["tour_member"]=not through_q_school
	ensure_career_systems()
	if not origin.is_empty():
		data["origins"]=origin.duplicate(true)
		data["amateur_circuit"]={"open":true,"events":{},"history":[],"titles":[],"wins":0,"losses":0}
		var origin_traits:Dictionary=origin.traits
		player(0).ageing.resilience=clampf(float(player(0).ageing.resilience)*(1.3-float(origin_traits.resilience)/140.0),0.35,1.7)
	save_career()

func season() -> int:
	return int((int(data.turn)-1)/26)+1

func local_turn() -> int:
	return (int(data.turn)-1)%26+1

func event_at(turn: int) -> Dictionary:
	var t = (turn-1)%26+1
	for item in CALENDAR:
		if t>=item.start and t<item.start+item.duration:
			var e = item.duplicate()
			e["absolute_start"] = turn-t+int(item.start)
			return e
	return {}

func event_key(event: Dictionary) -> String:
	return str(event.get("absolute_start",-1))

func player(id: int) -> Dictionary:
	return data.players[id]

func total_points(id: int) -> int:
	var total = 0
	for entry in data.ledger:
		if int(entry.id)==id and int(data.turn)-int(entry.turn)<52: total += int(entry.points)
	return total

func rankings(one_year: bool = false) -> Array:
	var result: Array = []
	var totals: Dictionary = {}
	for entry in data.ledger:
		if int(data.turn)-int(entry.turn)<52 and (not one_year or int(entry.turn)>=(season()-1)*26+1):
			var id = int(entry.id)
			totals[id] = int(totals.get(id,0))+int(entry.points)
	for i in range(data.players.size()):
		if is_retired(i) or not is_pro(i): continue
		result.append({"id":i,"points":int(totals.get(i,0))})
	result.sort_custom(func(a,b): return a.points>b.points if a.points!=b.points else a.id<b.id)
	return result

func active_event() -> bool:
	return not data.get("event",{}).is_empty()

func event_kind(e: Dictionary) -> String:
	return str(e.get("kind","Ranking"))

func age_of(id: int) -> int:
	return age_at(id,int(data.turn))

func eligible_field(e: Dictionary) -> Array:
	var n = int(e.get("field",128))
	var rule = str(e.get("entry","open"))
	var result: Array = []
	if rule=="open":
		if not is_retired(0) and is_pro(0): result.append(0)
		for item in rankings():
			if int(item.id)!=0 and result.size()<n: result.append(int(item.id))
		return result
	if rule=="champions":
		for item in data.get("champions",[]):
			if int(data.turn)-int(item.turn)<26 and not is_retired(int(item.id)) and is_pro(int(item.id)) and not result.has(int(item.id)): result.append(int(item.id))
		if result.size()>n: result.resize(n)
	for item in rankings(rule=="season"):
		var id = int(item.id)
		if rule=="seniors" and age_of(id)<40: continue
		if not result.has(id): result.append(id)
		if result.size()>=n: break
	return result

func eligibility(e: Dictionary) -> String:
	if e.is_empty(): return ""
	var rule = str(e.get("entry","open"))
	match rule:
		"open": return "Open to tour players"
		"seniors": return "Age 40+; limited senior field"
		"season": return "Top %d on season ranking" % e.field
		"champions": return "Recent event champions; remaining places by world rank"
		_: return "Top %d by world rank (simulated invitation)" % e.field

func can_enter() -> bool:
	if active_event() or is_retired(0) or not is_pro(0): return false
	var e = event_at(int(data.turn))
	return not e.is_empty() and int(data.turn)==int(e.absolute_start) and not data.events_done.has(event_key(e)) and eligible_field(e).has(0)

func shuffled(draw: Array) -> Array:
	for i in range(draw.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var temp = draw[i]
		draw[i] = draw[j]
		draw[j] = temp
	return draw

func new_draw(e: Dictionary, include_player: bool) -> Array:
	var entrants = eligible_field(e)
	if not include_player:
		entrants.erase(0)
		if str(e.get("entry","open"))=="open":
			for item in rankings():
				if int(item.id)!=0 and not entrants.has(int(item.id)) and entrants.size()<int(e.field): entrants.append(int(item.id))
	# Pad to the next power of two; distribute byes to separate pairs.
	if entrants.is_empty(): return [-1,-1]
	var size = 2
	while size<entrants.size(): size*=2
	var byes = size-entrants.size()
	var draw: Array = []
	var seeded = entrants.slice(0,byes)
	var rest = shuffled(entrants.slice(byes))
	for id in seeded:
		draw.append(id)
		draw.append(-1)
	draw.append_array(rest)
	return draw

func initial_round(size: int) -> int:
	var r = 6
	while size>2:
		size = int(size/2)
		r-=1
	return r

func enter_event() -> bool:
	if not can_enter(): return false
	var e = event_at(int(data.turn))
	var draw = new_draw(e,true)
	data.event = {"info":e,"draw":draw,"round":initial_round(draw.size()),"results":[]}
	charge_event(e)
	# A seeded bye needs no match or player input.
	while active_event() and opponent_id()==-1:
		resolve_round(true,false)
	save_career()
	return true

func opponent_id() -> int:
	if not active_event(): return -1
	var d: Array = data.event.draw
	var i=-1
	for j in range(d.size()):
		if int(d[j])==0:
			i=j
			break
	if i<0: return -1
	return int(d[i+1 if i%2==0 else i-1])

func best_of() -> int:
	if not active_event(): return 7
	var r = int(data.event.round)
	return int(data.event.info.get("formats",[7,7,7,7,9,11,17])[r])

func round_turn(event: Dictionary, r: int) -> int:
	var duration = int(event.duration)
	var offset = 0
	if duration==2: offset = [0,0,1,1,1,1,1][r]
	if duration==3: offset = [0,0,1,1,2,2,2][r]
	return int(event.get("absolute_start",data.turn))+offset

func can_play() -> bool:
	return active_event() and int(data.turn)>=round_turn(data.event.info,int(data.event.round))

func advance() -> bool:
	if active_event() and can_play(): return false
	while not data.get("spectator_event",{}).is_empty(): advance_spectator_round()
	var e = event_at(int(data.turn))
	if not active_event() and not e.is_empty() and int(data.turn)==int(e.absolute_start) and not data.events_done.has(event_key(e)):
		data.events_done[event_key(e)] = "Skipped" if eligible_field(e).has(0) else "Not qualified"
		play_skipped_event(e)
	train_fortnight()
	settle_fortnight()
	data.turn = int(data.turn)+1
	progress_personal_life()
	if local_turn()==1:
		review_tour_cards()
		annual_development()
		ensure_career_systems()
	save_career()
	return true

func average(id: int) -> float:
	var sum = 0.0
	for value in player(id).skills: sum+=float(value)
	return sum/11.0

func npc_winner(a: int,b: int) -> int:
	if a<0: return b
	if b<0: return a
	var probability = clampf(0.5+(competitive_rating(a)-competitive_rating(b))*0.013,0.12,0.88)
	return a if rng.randf()<probability else b

func award(id: int,round_index: int,event: Dictionary):
	if id<0: return
	if id!=0: note_competition(id,int(event.get("absolute_start",data.turn)))
	if round_index==7:
		var p=player(id)
		p["oldest_title_age"]=maxi(int(p.get("oldest_title_age",0)),age_at(id,int(event.get("absolute_start",data.turn))))
	if event_kind(event)=="Ranking":
		var pts = prize_for(event,round_index)
		data.ledger.append({"id":id,"points":pts,"turn":int(event.get("absolute_start",data.turn))})
	var prize=prize_for(event,round_index)
	var p=player(id)
	p.stats.earnings=int(p.stats.earnings)+prize
	if id==0:
		data.earnings = int(data.get("earnings",0))+prize
		cash_entry(prize,"Prize money — "+str(event.name))
		var commission=roundi(prize*agent_rate())
		if commission>0: cash_entry(-commission,"Agent commission")
	if round_index==7:
		p.stats.titles=int(p.stats.titles)+1
		if event_kind(event)=="Ranking": p.stats.ranking_titles=int(p.stats.ranking_titles)+1
		if str(event.name) in ["Masters","UK Championship","World Championship"]: p.stats.triple_crown=int(p.stats.triple_crown)+1
		add_news("%s wins the %s." % [p.name,event.name])
	if round_index==7 and event_kind(event)!="Seniors":
		data.champions.append({"id":id,"turn":int(event.get("absolute_start",data.turn))})

func complete_match(won: bool, our_frames: int, their_frames: int, high_break: int,details:Dictionary={}):
	if not active_event() or opponent_id()<0 or not can_play(): return
	var e: Dictionary = data.event
	if event_kind(e.info) in ["Qualification","Amateur"]:
		var other:int=opponent_id()
		record_shot_stats(0,e.info,details.get("0",{}),our_frames,their_frames)
		record_shot_stats(other,e.info,details.get(str(other),{}),their_frames,our_frames)
	if event_kind(e.info)=="Qualification":
		complete_q_school(won,our_frames,their_frames,high_break)
		return
	if event_kind(e.info)=="Amateur":
		complete_amateur(won,our_frames,their_frames,high_break)
		return
	var r = int(e.round)
	var opp = opponent_id()
	note_competition(0,int(data.turn))
	note_competition(opp,int(data.turn))
	data.history.append({"event":e.info.name,"round":ROUND_NAMES[r],"opponent":player(opp).name,"us":our_frames,"them":their_frames,"turn":int(data.turn),"break":high_break})
	record_result(0,opp,our_frames,their_frames,e.info,r,details,high_break)
	var key = "wins" if won else "losses"
	data[key] = int(data[key])+1
	resolve_round(won,true)
	data["match_snapshot"]={}
	match_requested = false
	save_career()

func resolve_round(won: bool, played: bool):
	var e: Dictionary = data.event
	var r = int(e.round)
	var opp = opponent_id()
	var next: Array = []
	var previous: Array = e.draw
	for i in range(0,previous.size(),2):
		var a = int(previous[i])
		var b = int(previous[i+1])
		var w = (0 if won else opp) if a==0 or b==0 else settle_npc_pair(e,a,b,r)
		var loser = b if w==a else a
		award(loser,r,e.info)
		next.append(w)
		e.results.append({"round":r,"winner":w,"loser":loser})
	if won and r<6:
		e.draw = next
		e.round = r+1
	else:
		data.events_done[event_key(e.info)] = "Champion" if won else ROUND_NAMES[r]
		if r<6:
			data.spectator_event={"info":e.info,"draw":next,"round":r+1,"results":e.results.duplicate(true),"watched":{}}
		else:
			award(int(next[0]),7,e.info)
		data.event = {}

func play_skipped_event(e: Dictionary):
	var draw = new_draw(e,false)
	for r in range(initial_round(draw.size()),7):
		var next: Array = []
		for i in range(0,draw.size(),2):
			var a = int(draw[i])
			var b = int(draw[i+1])
			var w = npc_winner(a,b)
			if a>=0 and b>=0: record_npc_match(a,b,w,e,r)
			award(b if w==a else a,r,e)
			next.append(w)
		draw = next
	award(int(draw[0]),7,e)

# All players have individual age curves. No age cutoff for any competition.
func ensure_longevity():
	var migrating=not data.has("longevity_version")
	for p in data.players:
		if not p.has("debut_turn"): p["debut_turn"]=1
		if not p.has("retired"): p["retired"]=false
		if not p.has("ageing"):
			var prng=RandomNumberGenerator.new()
			prng.seed=7919+int(p.id)*104729+int(p.age)*31
			p["ageing"]={"peak_shift":prng.randi_range(-5,10),"resilience":prng.randf_range(0.45,1.55)}
		for key in ["first_competition","last_competition","oldest_title_age","retired_turn","comebacks"]:
			if not p.has(key): p[key]=0
	if not data.has("longevity_log"): data["longevity_log"]=[]
	if not data.has("last_ageing_season"): data["last_ageing_season"]=season()
	if migrating:
		for entry in data.ledger:
			if int(entry.turn)>0 and int(entry.id)!=0: note_competition(int(entry.id),int(entry.turn))
		for h in data.history: note_competition(0,int(h.turn))
		for c in data.champions:
			var p=player(int(c.id))
			p["oldest_title_age"]=maxi(int(p.oldest_title_age),age_at(int(c.id),int(c.turn)))
		data["longevity_version"]=1

func age_at(id:int,turn:int)->int:
	var p=player(id)
	var debut=int(p.get("debut_turn",1))
	return int(p.age)+maxi(0,int((turn-1)/26)-int((debut-1)/26))

func is_retired(id:int)->bool:
	return bool(player(id).get("retired",false))

func note_competition(id:int,turn:int):
	if turn<1: return
	var p=player(id)
	var first=int(p.get("first_competition",0))
	p["first_competition"]=turn if first==0 else mini(first,turn)
	p["last_competition"]=maxi(int(p.get("last_competition",0)),turn)

func career_span(id:int)->float:
	var p=player(id)
	var first=int(p.get("first_competition",0))
	if first==0: return 0.0
	return maxf(0.0,float(int(p.get("last_competition",first))-first)/26.0)

func oldest_competition_age(id:int)->int:
	var last=int(player(id).get("last_competition",0))
	return age_at(id,last) if last>0 else 0

func longevity_records()->Array:
	var records:Array=[]
	for p in data.players:
		var id=int(p.id)
		if int(p.get("first_competition",0))>0:
			records.append({"id":id,"span":career_span(id),"oldest":oldest_competition_age(id),"oldest_title":int(p.get("oldest_title_age",0))})
	records.sort_custom(func(a,b): return a.span>b.span if a.span!=b.span else a.id<b.id)
	return records

func add_longevity_log(message:String):
	data.longevity_log.append({"turn":int(data.turn),"text":message})

func set_retired(id:int,retire:bool)->bool:
	if is_retired(id)==retire or active_event(): return false
	var p=player(id)
	p["retired"]=retire
	if retire:
		p["retired_turn"]=int(data.turn)
		add_longevity_log("%s retired at age %d." % [p.name,age_of(id)])
	else:
		p["retired_turn"]=0
		p["comebacks"]=int(p.comebacks)+1
		p["tour_member"]=false
		p["card_until"]=0
		add_longevity_log("%s returned to competition at age %d." % [p.name,age_of(id)])
	if id==0: save_career()
	return true

func training_age_factor(id:int,skill:int)->float:
	var p=player(id)
	var adjusted=float(age_of(id))-float(p.ageing.peak_shift)
	var physical=skill in [0,4,5,6]
	var mental=skill in [7,8,9,10]
	var onset=36.0 if physical else (56.0 if mental else 44.0)
	if adjusted<25.0: return 1.15
	return clampf(1.0-maxf(0.0,adjusted-onset)*0.019*float(p.ageing.resilience),0.15,1.0)

func develop_player(id:int):
	var p=player(id)
	var adjusted=float(age_of(id))-float(p.ageing.peak_shift)
	var resilience=float(p.ageing.resilience)
	for i in range(11):
		var physical=i in [0,4,5,6]
		var mental=i in [7,8,9,10]
		var onset=36.0 if physical else (56.0 if mental else 44.0)
		var level=int(p.skills[i])
		var delta=0
		if id!=0 and not is_retired(id) and adjusted<28.0:
			var growth=clampf((28.0-adjusted)*0.16*mastery_rate(level)*float(p.get("learning_speed",1.0))*float(p.get("aptitude",[1,1,1,1,1,1,1,1,1,1,1])[i]),0.0,3.0)
			delta=int(growth)+(1 if rng.randf()<fmod(growth,1.0) else 0)
		elif id!=0 and not is_retired(id) and mental and adjusted<onset:
			if rng.randf()<0.55*mastery_rate(level)*float(p.get("learning_speed",1.0)): delta=1
		if adjusted>onset:
			var rate=minf(4.0,(adjusted-onset)*(0.053 if physical else (0.032 if mental else 0.043))*resilience)
			delta-=int(rate)+(1 if rng.randf()<fmod(rate,1.0) else 0)
		p.skills[i]=clampi(level+delta,1,100)

func add_prospect(amateur:bool=false):
	var first=["Jack","Oliver","Ethan","Ryan","Liam","Daniel","Alex","Thomas","Callum","Ben","Luke","Noah","Adam","George","Harry","Jamie","Isaac","Jacob","Leo","Max","Sam","Nathan","Dylan","Owen"]
	var last=["Bennett","Clarke","Davies","Foster","Evans","Hughes","Morgan","Reed","Shaw","Turner","Wright","Wilson","Scott","Taylor","Baker","Cooper","Morris","Walker","Ward","Hill"]
	var names:Dictionary={}
	for p in data.players: names[p.name]=true
	var id=data.players.size()
	var n="%s %s" % [first[rng.randi_range(0,first.size()-1)],last[rng.randi_range(0,last.size()-1)]]
	if names.has(n): n+=" "+str(id)
	var skills:Array=[]
	var talent=rng.randf_range(48.0,78.0)
	for i in range(11): skills.append(clampi(roundi(rng.randfn(talent,9.0)),25,95))
	data.players.append({"id":id,"name":n,"age":rng.randi_range(16,55) if amateur and rng.randf()<0.45 else rng.randi_range(16,21),"skills":skills,"debut_turn":int(data.turn),"retired":false,"ageing":{"peak_shift":rng.randi_range(-5,10),"resilience":rng.randf_range(0.45,1.55)},"first_competition":0,"last_competition":0,"oldest_title_age":0,"retired_turn":0,"comebacks":0})
	player(id)["tour_member"]=not amateur
	ensure_player_systems(player(id))
	if not amateur: add_longevity_log("%s, age %d, joins the tour." % [n,age_of(id)])

func annual_development():
	ensure_longevity()
	if int(data.last_ageing_season)>=season(): return
	data.last_ageing_season=season()
	var active_count=0
	for p in data.players:
		var id=int(p.id)
		develop_player(id)
		if id!=0 and is_pro(id):
			var adjusted=float(age_of(id))-float(p.ageing.peak_shift)
			if not is_retired(id):
				var chance=clampf(maxf(0.0,adjusted-43.0)*0.009*float(p.ageing.resilience)+maxf(0.0,55.0-average(id))*0.006,0.0,0.65)
				if rng.randf()<chance: set_retired(id,true)
			elif int(data.turn)-int(p.retired_turn)>=26 and average(id)>38.0 and rng.randf()<0.035:
				set_retired(id,false)
		if not is_retired(id) and is_pro(id): active_count+=1
	# Keep the tour populated without recycling identities or deleting records.
	while active_count<(129 if is_pro(0) and not is_retired(0) else 128):
		qualify_npc()
		active_count+=1

# Two compact 16-player qualification events in the opening fortnight.
# Q School is separate from the professional tour, rankings and prize money.
func ensure_q_school():
	if not data.has("q_school"): data["q_school"]={"season":season(),"attempts":0,"history":[],"last_result":""}
	for p in data.players:
		if not p.has("tour_member"): p["tour_member"]=true

func is_pro(id:int)->bool:
	return bool(player(id).get("tour_member",true))

func q_attempts_used()->int:
	var q:Dictionary=data.q_school
	return int(q.attempts) if int(q.season)==season() else 0

func can_enter_q_school()->bool:
	return not active_event() and not is_retired(0) and not is_pro(0) and local_turn()==1 and q_attempts_used()<2

func enter_q_school()->bool:
	if not can_enter_q_school(): return false
	if data.has("amateur_circuit"): data.amateur_circuit.open=false
	var q:Dictionary=data.q_school
	if int(q.season)!=season():
		q.season=season()
		q.attempts=0
		q.last_result=""
	q.attempts=int(q.attempts)+1
	var amateurs:Array=[]
	for p in data.players:
		if int(p.id)>0 and not is_pro(int(p.id)) and not is_retired(int(p.id)): amateurs.append(int(p.id))
	while amateurs.size()<15:
		add_prospect(true)
		amateurs.append(data.players.size()-1)
	amateurs=shuffled(amateurs)
	var entrants:Array=[0]
	entrants.append_array(amateurs.slice(0,15))
	var info={"name":"Q School — Event %d" % int(q.attempts),"start":1,"duration":1,"kind":"Qualification","field":16,"entry":"amateur","prize":0,"formats":[7,7,7,7,7,7,7],"major":false,"absolute_start":int(data.turn)}
	data.event={"info":info,"draw":shuffled(entrants),"round":3,"results":[]}
	q.last_result="In progress"
	save_career()
	return true

func complete_q_school(won:bool,our_frames:int,their_frames:int,high_break:int):
	var e:Dictionary=data.event
	var q:Dictionary=data.q_school
	var round_index=int(e.round)
	var opp=opponent_id()
	q.history.append({"event":e.info.name,"round":ROUND_NAMES[round_index],"opponent":player(opp).name,"us":our_frames,"them":their_frames,"turn":int(data.turn),"break":high_break,"won":won})
	var next:Array=[]
	var draw:Array=e.draw
	for i in range(0,draw.size(),2):
		var a=int(draw[i])
		var b=int(draw[i+1])
		var w=(0 if won else opp) if a==0 or b==0 else npc_winner(a,b)
		next.append(w)
		e.results.append({"round":round_index,"winner":w,"loser":b if w==a else a})
	if won and round_index<6:
		e.draw=next
		e.round=round_index+1
	else:
		if won:
			player(0)["tour_member"]=true
			player(0)["card_until"]=season()+1
			q.last_result="Professional tour card earned"
			add_longevity_log("%s qualified through Q School at age %d." % [player(0).name,age_of(0)])
		else:
			q.last_result="Eliminated — "+ROUND_NAMES[round_index]
		data.event={}
	data["match_snapshot"]={}
	match_requested=false
	save_career()

func origin_training_factor()->float:
	if not data.has("origins"): return 1.0
	var traits:Dictionary=data.origins.traits
	return clampf(0.8+(float(traits.learning)+float(traits.discipline))/500.0,0.9,1.2)

func origin_path(n:int)->String:
	return "user://origins_slot_%d.json"%n

func origin_slot(n:int)->Dictionary:
	for path in [origin_path(n),origin_path(n)+".bak"]:
		if not FileAccess.file_exists(path): continue
		var f=FileAccess.open(path,FileAccess.READ)
		if f==null: continue
		var d=JSON.parse_string(f.get_as_text())
		if d is Dictionary and d.has("ages") and d.has("skills") and d.has("rng_state"): return d
	return {}

func save_origin():
	if origin_draft.is_empty(): return
	var path=origin_path(slot)
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null: return
	f.store_string(JSON.stringify(origin_draft))
	f.close()
	var absolute=ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".bak"): DirAccess.remove_absolute(absolute+".bak")
		DirAccess.rename_absolute(absolute,absolute+".bak")
	DirAccess.rename_absolute(absolute+".tmp",absolute)

func begin_origin(n:String,entry_age:int)->bool:
	if exists() or not origin_draft.is_empty() or entry_age<16 or n.strip_edges().is_empty(): return false
	origin_draft=Origins.new_story(n,entry_age,rng.randi())
	save_origin()
	return true

func origin_choose(index:int)->bool:
	if exists() or origin_draft.is_empty() or not Origins.choose(origin_draft,index): return false
	save_origin()
	return true

func origin_memory(value:int)->bool:
	if exists() or origin_draft.is_empty() or not Origins.memory_press(origin_draft,value): return false
	save_origin()
	return true

func origin_mini(score:int)->bool:
	if exists() or origin_draft.is_empty() or not Origins.finish_mini(origin_draft,score): return false
	save_origin()
	return true

func finish_origin()->bool:
	if exists() or origin_draft.is_empty() or not Origins.ready_to_finish(origin_draft): return false
	var d=origin_draft.duplicate(true)
	create_player(str(d.name),d.skills,true,int(d.entry_age),d)
	if not slot_data(slot).has("origins"): return false
	for path in [origin_path(slot),origin_path(slot)+".bak",origin_path(slot)+".tmp"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	origin_draft={}
	return true

func ensure_player_systems(p:Dictionary):
	# Aptitude influences development speed, never an individual skill ceiling.
	if not p.has("aptitude"):
		var prng=RandomNumberGenerator.new()
		prng.seed=123457+int(p.id)*617+int(p.age)*31
		var aptitude:Array=[]
		for i in range(11): aptitude.append(prng.randf_range(0.78,1.22))
		p["aptitude"]=aptitude
		if not p.has("learning_speed"): p["learning_speed"]=prng.randf_range(0.82,1.18)
		if not p.has("plan"): p["plan"]=0 if int(p.id)==0 else prng.randi_range(0,PLANS.size()-1)
	p.erase("potential")
	# Discard obsolete temporary modifiers in older saves.
	for key in ["form","confidence","fatigue"]: p.erase(key)
	if not p.has("card_until"): p["card_until"]=season()+1
	if not p.has("stats"): p["stats"]={"wins":0,"losses":0,"frames_won":0,"frames_lost":0,"deciders_won":0,"deciders_lost":0,"centuries":0,"maximums":0,"highest":0,"pots":0,"attempts":0,"long_pots":0,"long_attempts":0,"safeties":0,"safety_attempts":0,"earnings":0,"titles":0,"ranking_titles":0,"triple_crown":0,"best_rank":0}
	if not p.has("rivals"): p["rivals"]={}

func ensure_career_systems():
	for p in data.players: ensure_player_systems(p)
	ensure_personal_life()
	if data.has("origins") and not data.has("amateur_circuit"):
		data["amateur_circuit"]={"open":not is_pro(0) and data.q_school.history.is_empty() and q_attempts_used()==0,"events":{},"history":[],"titles":[],"wins":0,"losses":0}
	if not data.has("finance"):
		data["finance"]={"cash":5000+int(data.get("earnings",0)),"entries":[],"coach":0,"agent":0,"facility":0,"partner":false,"sponsor":0,"equipment":0}
	if not data.has("spectator_event"): data["spectator_event"]={}
	if not data.has("news"): data["news"]=[]
	if not data.has("match_archive"): data["match_archive"]=[]
	if not data.has("season_archive"): data["season_archive"]=[]
	if not data.has("ranking_money_version"):
		# Historic seeded amounts are retained as estimated ranking earnings.
		data["ranking_money_version"]=1

func prize_for(event:Dictionary,round_index:int)->int:
	return roundi(float(event.get("prize",100000))*float(POINTS[clampi(round_index,0,7)])/10000.0)

func add_news(message:String):
	data.news.append({"turn":int(data.turn),"text":message})
	while data.news.size()>300: data.news.pop_front()

func cash_entry(amount:int,reason:String):
	data.finance.cash=int(data.finance.cash)+amount
	data.finance.entries.append({"turn":int(data.turn),"amount":amount,"reason":reason})
	while data.finance.entries.size()>250: data.finance.entries.pop_front()

func agent_rate()->float:
	return [0.0,0.08,0.15][int(data.finance.agent)]

func set_management(key:String,value:int):
	var limits={"coach":4,"agent":2,"facility":2,"equipment":2,"partner":1}
	if not limits.has(key) or value<0 or value>int(limits[key]): return
	if key=="equipment" and value>int(data.finance.equipment):
		var cost=350*(value-int(data.finance.equipment))
		if int(data.finance.cash)<cost: return
		cash_entry(-cost,"Equipment upgrade")
	data.finance[key]=bool(value) if key=="partner" else value
	save_career()

func charge_event(event:Dictionary):
	var overseas=str(event.name) in ["Shanghai Masters","China Open","Wuhan Open","Shenzhen Open","International Championship","German Masters","World Open"]
	cash_entry(-950 if overseas else -220,"Travel and accommodation — "+str(event.name))

func training_support(skill:int)->float:
	var f:Dictionary=data.finance
	var coach=int(f.coach)
	var groups=[[],[0,4,5,6],[1,2,3,10],[3,7,8],[8,9,10]]
	var bonus=0.25 if skill in groups[coach] else 0.0
	return float(player(0).learning_speed)*(1.0+bonus+float(f.facility)*0.12+(0.10 if bool(f.partner) else 0.0)+float(f.equipment)*0.04)

func settle_fortnight():
	var f:Dictionary=data.finance
	if not is_retired(0):
		var costs=90+[0,180,180,180,180][int(f.coach)]+[0,100,280][int(f.facility)]+(55 if bool(f.partner) else 0)
		cash_entry(-costs,"Living and practice costs")
		if is_pro(0):
			var rank=world_rank(0)
			var sponsor=0 if rank>96 else (100 if rank>64 else (300 if rank>32 else (800 if rank>16 else 1700)))
			sponsor=roundi(sponsor*(1.0+float(f.agent)*0.18))
			if sponsor>0: cash_entry(sponsor,"Sponsorship income")
			f.sponsor=sponsor
			if rank<=32 and local_turn()%6==0: cash_entry(400+rank*5,"Exhibition appearance fee")

func world_rank(id:int)->int:
	var list=rankings()
	for i in range(list.size()):
		if int(list[i].id)==id: return i+1
	return 9999

func set_plan(index:int):
	if index<0 or index>=PLANS.size(): return
	player(0).plan=index
	save_career()

func effective_skills(id:int)->Array:
	var p=player(id)
	var plan=int(p.plan)
	var mods=[
		[0,0,0,0,0,0,0,0,0,0,0],
		[5,3,-2,-2,0,1,0,-5,-3,0,0],
		[-3,-3,0,3,0,0,0,5,4,1,2],
		[0,5,4,-1,1,2,0,-4,0,-2,2],
		[1,2,1,4,0,0,0,2,2,-2,0],
		[-2,0,3,2,2,-2,0,2,4,0,1],
		[-4,-3,0,4,0,2,1,6,2,0,1]]
	var out:Array=[]
	for i in range(11):
		out.append(clampf(float(p.skills[i])+float(mods[plan][i]),1.0,100.0)/5.0)
	return out

func competitive_rating(id:int)->float:
	return average(id)

const SHOT_STAT_KEYS=["shots","model_shots","attempts","pots","long_attempts","long_pots","balls_potted","safety_attempts","safeties","escape_attempts","escapes","snookers_laid","fouls","foul_points","breaks","break_points","fifties","centuries","maximums","frames_measured","frames_won","frames_lost","wins","losses"]

func merge_shot_stats(a:Dictionary,b:Dictionary)->Dictionary:
	var result:Dictionary={}
	for k in SHOT_STAT_KEYS: result[k]=int(a.get(k,0))+int(b.get(k,0))
	result["highest"]=maxi(int(a.get("highest",0)),int(b.get("highest",0)))
	return result

func shot_event_key(e:Dictionary)->String:
	return "%d:%s:%s" % [season(),str(e.get("absolute_start",e.get("start",0))),str(e.get("name",""))]

func shot_stats_for(id:int,scope:int,e:Dictionary)->Dictionary:
	var all:Dictionary=data.get("shot_statistics",{})
	var bucket:Dictionary=all.get(str(id),{})
	if scope==1: return bucket.get("events",{}).get(shot_event_key(e),{}).duplicate(true)
	if scope==2: return bucket.get("seasons",{}).get(str(season()),{}).duplicate(true)
	return bucket.get("lifetime",{}).duplicate(true)

func record_shot_stats(id:int,e:Dictionary,raw:Dictionary,fw:int,fl:int):
	var delta=raw.duplicate(true)
	delta["frames_won"]=fw
	delta["frames_lost"]=fl
	delta["wins"]=1 if fw>fl else 0
	delta["losses"]=1 if fw<fl else 0
	if not data.has("shot_statistics"): data["shot_statistics"]={}
	var all:Dictionary=data.shot_statistics
	var k=str(id)
	if not all.has(k): all[k]={"events":{},"seasons":{},"lifetime":{}}
	var bucket:Dictionary=all[k]
	var ek=shot_event_key(e)
	var sk=str(season())
	bucket.events[ek]=merge_shot_stats(bucket.events.get(ek,{}),delta)
	bucket.seasons[sk]=merge_shot_stats(bucket.seasons.get(sk,{}),delta)
	bucket.lifetime=merge_shot_stats(bucket.lifetime,delta)

func record_result(a:int,b:int,fa:int,fb:int,event:Dictionary,round_index:int,details:Dictionary={},high:int=0):
	if a<0 or b<0: return
	for id in [a,b]:
		var p=player(id)
		var opponent=b if id==a else a
		var won=(fa>fb) if id==a else (fb>fa)
		var fwin=fa if id==a else fb
		var flost=fb if id==a else fa
		var key="wins" if won else "losses"
		p.stats[key]=int(p.stats[key])+1
		p.stats.frames_won=int(p.stats.frames_won)+fwin
		p.stats.frames_lost=int(p.stats.frames_lost)+flost
		if absi(fa-fb)==1:
			var decider="deciders_won" if won else "deciders_lost"
			p.stats[decider]=int(p.stats[decider])+1
		var h2h=p.rivals.get(str(opponent),{"wins":0,"losses":0})
		h2h[key]=int(h2h[key])+1
		p.rivals[str(opponent)]=h2h
		var rk=world_rank(id) if id==0 else 0
		if rk>0 and rk<9999 and (int(p.stats.best_rank)==0 or rk<int(p.stats.best_rank)): p.stats.best_rank=rk
		var ds:Dictionary=details.get(str(id),{})
		record_shot_stats(id,event,ds,fwin,flost)
		for stat in ["centuries","maximums","pots","attempts","long_pots","long_attempts","safeties","safety_attempts"]:
			p.stats[stat]=int(p.stats[stat])+int(ds.get(stat,0))
		p.stats.highest=maxi(int(p.stats.highest),int(ds.get("highest",high if id==a else 0)))
		note_competition(id,int(data.turn))
		if id==0:
			if int(ds.get("maximums",0))>0: cash_entry(5000*int(ds.maximums),"Maximum-break bonus")
	if a==0 or b==0:
		add_news("%s beats %s %d–%d at %s." % [player(a if fa>fb else b).name,player(b if fa>fb else a).name,maxi(fa,fb),mini(fa,fb),event.name])
	data.match_archive.append({"a":a,"b":b,"fa":fa,"fb":fb,"event":event.name,"round":round_index,"turn":int(data.turn),"simulated":details.is_empty() or bool(details.get("instant_result",false))})

func record_npc_match(a:int,b:int,winner:int,event:Dictionary,round_index:int):
	var formats:Array=event.get("formats",[7,7,7,7,9,11,17])
	var target=int((int(formats[round_index])+1)/2)
	var losing=rng.randi_range(0,maxi(0,target-1))
	record_result(a,b,target if winner==a else losing,target if winner==b else losing,event,round_index)

func fast_match()->bool:
	if not can_play() or opponent_id()<0 or not data.get("match_snapshot",{}).is_empty(): return false
	var opponent=opponent_id()
	var target=int((best_of()+1)/2)
	var scores=[0,0]
	while maxi(int(scores[0]),int(scores[1]))<target:
		var winner=npc_winner(0,opponent)
		scores[0 if winner==0 else 1]+=1
	complete_match(scores[0]>scores[1],int(scores[0]),int(scores[1]),0)
	return true

func review_tour_cards():
	var list=rankings()
	var previous=season()-1
	var season_points:Dictionary={}
	for entry in data.ledger:
		if int(entry.turn)>=(previous-1)*26+1 and int(entry.turn)<int(data.turn):
			var key=int(entry.id)
			season_points[key]=int(season_points.get(key,0))+int(entry.points)
	var wildcard:Array=[]
	for i in range(64,list.size()):
		var id=int(list[i].id)
		if int(season_points.get(id,0))>0: wildcard.append(id)
	wildcard.sort_custom(func(a,b): return int(season_points.get(a,0))>int(season_points.get(b,0)) if int(season_points.get(a,0))!=int(season_points.get(b,0)) else int(a)<int(b))
	if wildcard.size()>8: wildcard.resize(8)
	# Permanent annual snapshots, including all current pros.
	for i in range(list.size()):
		var id=int(list[i].id)
		var p=player(id)
		var rank=i+1
		if int(p.stats.best_rank)==0 or rank<int(p.stats.best_rank): p.stats.best_rank=rank
		data.season_archive.append({"season":previous,"id":id,"rank":rank,"points":int(list[i].points)})
		if rank<=64:
			p.card_until=maxi(int(p.card_until),season())
		elif wildcard.has(id):
			p.card_until=maxi(int(p.card_until),season()+1)
		elif int(p.card_until)<season():
			p.tour_member=false
			add_news("%s loses their tour card and may requalify." % p.name)
	# Remaining places are filled by the annual development/prospect process.

func qualify_npc():
	var candidates:Array=[]
	for p in data.players:
		var id=int(p.id)
		if id!=0 and not is_pro(id) and not is_retired(id): candidates.append(id)
	while candidates.size()<8:
		add_prospect(true)
		candidates.append(data.players.size()-1)
	candidates=shuffled(candidates).slice(0,8)
	while candidates.size()>1:
		var winners:Array=[]
		for i in range(0,candidates.size(),2): winners.append(npc_winner(int(candidates[i]),int(candidates[i+1])))
		candidates=winners
	var p=player(int(candidates[0]))
	p.tour_member=true
	p.card_until=season()+1
	add_longevity_log("%s, age %d, earns a tour card through simulated Q School." % [p.name,age_of(int(p.id))])

func tournament_view()->Dictionary:
	if active_event(): return data.event
	return data.get("spectator_event",{})

func watched_key(a:int,b:int,r:int)->String:
	return "%d:%d:%d" % [r,mini(a,b),maxi(a,b)]

func can_watch_pair(a:int,b:int)->bool:
	var bracket=tournament_view()
	if bracket.is_empty() or event_kind(bracket.info) in ["Qualification","Amateur"] or a<=0 or b<=0: return false
	var draw:Array=bracket.draw
	for i in range(0,draw.size(),2):
		if int(draw[i])==a and int(draw[i+1])==b:
			return not bracket.get("watched",{}).has(watched_key(a,b,int(bracket.round)))
	return false

func request_watch(a:int,b:int)->bool:
	if not can_watch_pair(a,b): return false
	var bracket=tournament_view()
	watch_request={"a":a,"b":b,"round":int(bracket.round),"event":str(bracket.info.name),"best_of":int(bracket.info.formats[int(bracket.round)])}
	match_requested=false
	return true

func save_watch_result(fa:int,fb:int,metrics:Dictionary):
	if watch_request.is_empty(): return
	var req=watch_request.duplicate()
	watch_request={}
	var a=int(req.a)
	var b=int(req.b)
	if fa==fb or not can_watch_pair(a,b): return
	var bracket=tournament_view()
	if not bracket.has("watched"): bracket["watched"]={}
	bracket.watched[watched_key(a,b,int(req.round))]={"fa":fa,"fb":fb,"metrics":metrics}
	save_career()

func settle_npc_pair(bracket:Dictionary,a:int,b:int,r:int)->int:
	if a<0: return b
	if b<0: return a
	var key=watched_key(a,b,r)
	var result:Dictionary=bracket.get("watched",{}).get(key,{})
	if not result.is_empty():
		var fa=int(result.fa)
		var fb=int(result.fb)
		record_result(a,b,fa,fb,bracket.info,r,result.metrics)
		return a if fa>fb else b
	var winner=npc_winner(a,b)
	record_npc_match(a,b,winner,bracket.info,r)
	return winner

func advance_spectator_round()->bool:
	var bracket:Dictionary=data.get("spectator_event",{})
	if bracket.is_empty(): return false
	var r=int(bracket.round)
	var draw:Array=bracket.draw
	var next:Array=[]
	for i in range(0,draw.size(),2):
		var a=int(draw[i])
		var b=int(draw[i+1])
		var winner=settle_npc_pair(bracket,a,b,r)
		var loser=b if winner==a else a
		award(loser,r,bracket.info)
		bracket.results.append({"round":r,"winner":winner,"loser":loser})
		next.append(winner)
	if r==6:
		award(int(next[0]),7,bracket.info)
		data.spectator_event={}
	else:
		bracket.round=r+1
		bracket.draw=next
		bracket.watched={}
	save_career()
	return true

func location_for(event:Dictionary)->String:
	var n=str(event.name)
	if n in ["Shanghai Masters","China Open","Wuhan Open","Shenzhen Open","International Championship","World Open"]: return "China"
	if n=="German Masters": return "Germany"
	if n=="World Championship": return "Sheffield • Crucible"
	if n=="Masters": return "London"
	if n=="UK Championship": return "York"
	if n=="Northern Ireland Open": return "Northern Ireland"
	if n=="Scottish Open": return "Scotland"
	if n=="Welsh Open": return "Wales"
	return "United Kingdom"

func mastery_rate(level:int)->float:
	if level>=100: return 0.0
	return minf(0.92,0.20+0.72*pow(float(100-maxi(1,level))/75.0,0.8))

func training_chance(id:int,skill:int)->float:
	var p=player(id)
	var level=int(p.skills[skill])
	if level>=100: return 0.0
	var support=training_support(skill)*origin_training_factor() if id==0 else float(p.learning_speed)
	return clampf(mastery_rate(level)*training_age_factor(id,skill)*support*float(p.aptitude[skill]),0.001,0.95)

func latest_training_report()->Dictionary:
	var previous=int(data.turn)-1
	if previous<1: return {}
	var latest:Dictionary=data.get("last_training",{})
	if int(latest.get("turn",-1))==previous: return latest
	# Recover the most recent completed fortnight from saves predating this dashboard.
	var weeks:Array=[]
	for week in range(1,3):
		var row={"week":week,"text":"No training recorded","gain":0}
		for entry in data.get("training_log",[]):
			if int(entry.turn)==previous and int(entry.week)==week:
				row["text"]=str(entry.text)
				row["gain"]=1 if str(entry.text).contains(" → ") else 0
		weeks.append(row)
	return {"turn":previous,"weeks":weeks}

# Short optional introductory tournaments, available only to Origins graduates
# before their first Q School attempt. All results are separate from tour stats.
const AMATEUR_EVENTS=[
	{"turn":1,"name":"Local Club Open","field":8,"best":3,"level":44,"prize":120},
	{"turn":5,"name":"Regional Amateur Open","field":8,"best":3,"level":53,"prize":250},
	{"turn":10,"name":"Junior Championship","field":8,"best":3,"level":57,"prize":350,"max_age":21},
	{"turn":14,"name":"National Amateur Championship","field":16,"best":5,"level":65,"prize":1000},
	{"turn":20,"name":"International Amateur Open","field":16,"best":5,"level":71,"prize":2000},
	{"turn":24,"name":"Club Invitational","field":8,"best":3,"level":50,"prize":200}]
func amateur_open()->bool:
	return data.has("origins") and bool(data.get("amateur_circuit",{}).get("open",false)) and not is_pro(0) and not is_retired(0)

func amateur_event()->Dictionary:
	if not amateur_open() or active_event(): return {}
	for item in AMATEUR_EVENTS:
		if int(item.turn)!=local_turn() or age_of(0)>int(item.get("max_age",999)): continue
		var key="%d:%s" % [season(),item.name]
		if not data.amateur_circuit.events.has(key): return item.duplicate(true)
	return {}

func enter_amateur()->bool:
	var item=amateur_event()
	if item.is_empty(): return false
	var entrants:Array=[0]
	var count=int(item.field)-1
	# Generate or reuse age-eligible amateur opponents close to the event's standard.
	var pool:Array=[]
	for p in data.players:
		var id=int(p.id)
		if id>0 and not is_pro(id) and not is_retired(id) and age_of(id)<=int(item.get("max_age",999)) and absi(roundi(average(id))-int(item.level))<=13: pool.append(id)
	pool=shuffled(pool)
	for id in pool.slice(0,count): entrants.append(id)
	while entrants.size()<count+1:
		add_prospect(true)
		var id=data.players.size()-1
		var p=player(id)
		p.age=rng.randi_range(16,mini(48,int(item.get("max_age",48))))
		for i in range(11): p.skills[i]=clampi(roundi(rng.randfn(float(item.level),7.0)),20,92)
		entrants.append(id)
	var formats=[]
	for i in range(7): formats.append(int(item.best))
	var info={"name":item.name,"start":local_turn(),"absolute_start":int(data.turn),"duration":1,"kind":"Amateur","field":item.field,"entry":"amateur","prize":item.prize,"formats":formats,"major":false}
	data.event={"info":info,"draw":shuffled(entrants),"round":4 if int(item.field)==8 else 3,"results":[]}
	data.amateur_circuit.events["%d:%s" % [season(),item.name]]="In progress"
	save_career()
	return true

func complete_amateur(won:bool,our_frames:int,their_frames:int,high_break:int):
	var e:Dictionary=data.event
	var circuit:Dictionary=data.amateur_circuit
	var round_index=int(e.round)
	var opp=opponent_id()
	circuit.history.append({"event":e.info.name,"round":ROUND_NAMES[round_index],"opponent":player(opp).name,"us":our_frames,"them":their_frames,"turn":int(data.turn),"break":high_break})
	var key="wins" if won else "losses"
	circuit[key]=int(circuit[key])+1
	var next:Array=[]
	for i in range(0,e.draw.size(),2):
		var a=int(e.draw[i])
		var b=int(e.draw[i+1])
		var w=(0 if won else opp) if a==0 or b==0 else npc_winner(a,b)
		next.append(w)
		e.results.append({"round":round_index,"winner":w,"loser":b if w==a else a})
	if won and round_index<6:
		e.draw=next
		e.round=round_index+1
	else:
		var result="Champion" if won else ROUND_NAMES[round_index]
		circuit.events["%d:%s" % [season(),e.info.name]]=result
		if won:
			circuit.titles.append({"event":e.info.name,"turn":int(data.turn),"opponent":player(opp).name,"us":our_frames,"them":their_frames})
			cash_entry(int(e.info.prize),"Amateur prize — "+str(e.info.name))
		add_news("%s: %s." % [e.info.name,result])
		data.event={}
	data.match_snapshot={}
	match_requested=false
	save_career()

func quick_amateur()->bool:
	if not active_event():
		if not enter_amateur(): return false
	if event_kind(data.event.info)!="Amateur" or not data.get("match_snapshot",{}).is_empty(): return false
	while active_event() and event_kind(data.event.info)=="Amateur":
		if not fast_match(): break
	return not active_event()

const LUXURIES=[
	{"id":"watch","name":"Luxury watch","price":4500},
	{"id":"car","name":"Sports car","price":65000},
	{"id":"flat","name":"City apartment","price":180000},
	{"id":"table","name":"Private snooker room","price":28000},
	{"id":"villa","name":"Luxury villa","price":850000},
	{"id":"holiday","name":"Holiday home","price":320000},
	{"id":"supercar","name":"Supercar","price":250000},
	{"id":"yacht","name":"Motor yacht","price":1500000}]
func ensure_personal_life():
	if not data.has("life"):
		data["life"]={"partner":{},"children":[],"possessions":[],"history":[],"meeting":{},"last_meeting":0}
func life_note(message:String):
	data.life.history.append({"turn":int(data.turn),"text":message})
func progress_personal_life():
	ensure_personal_life()
	if age_of(0)<18 or not data.life.partner.is_empty() or not data.life.meeting.is_empty(): return
	if int(data.turn)-int(data.life.last_meeting)<6: return
	if rng.randf()<0.12:
		var names=["Alex","Jamie","Sam","Taylor","Morgan","Casey","Robin","Jordan","Avery","Cameron","Ellis","Charlie"]
		data.life.meeting={"name":names[rng.randi_range(0,names.size()-1)],"age":maxi(18,age_of(0)+rng.randi_range(-4,4)),"turn":int(data.turn)}
		data.life.last_meeting=int(data.turn)

func decide_meeting(accept:bool)->bool:
	ensure_personal_life()
	if age_of(0)<18 or data.life.meeting.is_empty() or not data.life.partner.is_empty(): return false
	var meeting:Dictionary=data.life.meeting
	if accept:
		data.life.partner={"name":meeting.name,"age":meeting.age,"since":int(data.turn),"married":false}
		life_note("Started a relationship with "+str(meeting.name)+".")
	else: life_note("Decided not to pursue a relationship with "+str(meeting.name)+".")
	data.life.meeting={}
	data.life.last_meeting=int(data.turn)
	save_career()
	return true

func marry_partner()->bool:
	var p:Dictionary=data.life.partner
	if p.is_empty() or bool(p.married) or int(data.turn)-int(p.since)<13: return false
	p.married=true
	life_note("Married "+str(p.name)+".")
	save_career()
	return true

func end_relationship()->bool:
	if data.life.partner.is_empty(): return false
	life_note("Ended relationship with "+str(data.life.partner.name)+".")
	data.life.partner={}
	data.life.last_meeting=int(data.turn)
	save_career()
	return true

func welcome_child(child_name:String)->bool:
	var name=child_name.strip_edges()
	if age_of(0)<18 or data.life.partner.is_empty() or name.is_empty() or int(data.turn)-int(data.life.partner.since)<26: return false
	for child in data.life.children:
		if int(data.turn)-int(child.born)<26: return false
	data.life.children.append({"name":name.left(36),"born":int(data.turn),"parent":data.life.partner.name})
	life_note("Welcomed "+name.left(36)+" to the family.")
	save_career()
	return true

func buy_luxury(id:String)->bool:
	for item in LUXURIES:
		if str(item.id)!=id: continue
		if int(data.finance.cash)<int(item.price) or data.life.possessions.has(id): return false
		cash_entry(-int(item.price),"Purchased "+str(item.name))
		data.life.possessions.append(id)
		life_note("Purchased "+str(item.name)+".")
		save_career()
		return true
	return false

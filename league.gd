extends Node

const ROLES=["TOP","JNG","MID","ADC","SUP"]
const REGIONS=["LCK","LPL","LEC","LCS","LCP","CBLOL"]
const COMMON=["Mechanics","Decision Making","Teamfighting","Communication","Consistency","Adaptability","Champion Pool","Mental"]
const SPECIAL=[
	["Farming","Trading","Weakside Play","Split Pushing","Frontlining","Teleport Usage"],
	["Jungle Farming","Pathing","Ganking","Objective Control","Counter-Jungling","Smite Control"],
	["Farming","Trading","Wave Control","Roaming","Burst Execution","Skirmishing"],
	["Farming","Positioning","Kiting","DPS Output","Objective Damage","Late-Game Carrying"],
	["Warding","Vision Denial","ADC Protection","Engage","Roaming","Shotcalling"]
]
const Draft=preload("res://draft.gd")
const Staff=preload("res://staff.gd")
const Champions=preload("res://champions.gd")
const PLANS=["Balanced","Early aggression","Scale late","Objective control","Split push","Protect ADC","Play through mid"]
const TRAITS=["Exceptional trainer","Average trainer","Poor trainer"]
const Handles=preload("res://handles.gd")
const Careers = preload("res://career_store.gd")
var active_slot := 0
var save_failed := false
var recovered_backup := false
var slot_previews:Dictionary = {}
const MatchSim=preload("res://match_sim.gd")
var rng=RandomNumberGenerator.new()
var data:Dictionary={}
var pending_match:Dictionary={}
var seed_rows:Array=[]

func _ready():
	rng.randomize()
	var source=JSON.parse_string(FileAccess.get_file_as_string("res://rosters.json"))
	if source is Array: seed_rows=source

func slot_preview(slot:int) -> Dictionary:
	if slot_previews.has(slot):
		return slot_previews[slot]
	if Careers.available(slot):
		return {}
	var record := Careers.read_slot(slot)
	if record.is_empty():
		return {"damaged":true}
	var info := _preview(record.career, record.recovered, record.modified)
	slot_previews[slot] = info
	return info

func _preview(career:Dictionary, backup:bool, modified:int) -> Dictionary:
	var club:Dictionary = career.teams[int(career.club)]
	return {"name":club.name, "tag":club.tag, "region":club.region, "wins":club.wins,
		"losses":club.losses, "year":career.year, "week":int(career.week)+1,
		"stage":career.stage, "pending":not career.pending.is_empty(),
		"drafting":not career.get("draft",[]).is_empty(),"backup":backup, "modified":modified}

func _activate(slot:int, backup:bool=false):
	active_slot = slot
	save_failed = false
	recovered_backup = backup
	pending_match = data.pending.duplicate(true)
	Careers.remember(slot)

func load_game(slot:int=0) -> bool:
	if slot == 0:
		slot = active_slot if active_slot else Careers.last_played()
	if save_failed and not save_game():
		return false
	slot_previews.erase(slot)
	var record := Careers.read_slot(slot)
	if record.is_empty():
		return false
	data = record.career
	var migrated:int=Handles.migrate(data)
	for p in data.players:
		if ensure_potential_tag(p): migrated+=1
	rng.state = int(str(data.rng))
	_activate(slot, record.recovered)
	slot_previews[slot] = _preview(data, record.recovered, record.modified)
	if migrated>0: save_game()
	return true

func _write(slot:int, backup:bool=false) -> bool:
	data["rng"] = str(rng.state)
	if not Careers.write_slot(slot, data, backup):
		return false
	slot_previews[slot] = _preview(data, false, FileAccess.get_modified_time(Careers.path_for(slot)))
	return true

func save_game() -> bool:
	if data.is_empty():
		return false
	save_failed = not _write(active_slot, recovered_backup)
	if not save_failed:
		recovered_backup = false
	return not save_failed

# Keep playing the new copy. The previous slot remains a separate checkpoint.
func save_as(slot:int) -> bool:
	if data.is_empty() or not Careers.available(slot) or not _write(slot):
		return false
	_activate(slot)
	return true

func import_career(path:String,slot:int) -> bool:
	if not Careers.available(slot) or (save_failed and not save_game()):
		return false
	var incoming := Careers.read_career(path)
	if incoming.is_empty() or not Careers.write_slot(slot,incoming):
		return false
	return load_game(slot)

func export_career(path:String) -> bool:
	if data.is_empty():
		return false
	data["rng"]=str(rng.state)
	return Careers.export_career(path,data)

func delete_slot(slot:int) -> bool:
	slot_previews.erase(slot)
	if not Careers.erase(slot):
		return false
	if slot == active_slot:
		active_slot = 0
		data = {}
		pending_match = {}
		save_failed = false
		recovered_backup = false
	return true

func club_error(title:String,tag:String,region:String)->String:
	if region not in REGIONS: return "Choose a region."
	if title.length()<1 or title.length()>28: return "Enter a club name of up to 28 characters."
	for i in range(title.length()):
		var c:=title.unicode_at(i)
		if c<32 or (c>=127 and c<=159) or c in [8203,8204,8205,8232,8233,65279] or (c>=8234 and c<=8238) or (c>=8294 and c<=8297):
			return "Please use visible characters."
	if tag.length()<2 or tag.length()>4: return "Enter a tag of 2 to 4 letters or digits."
	for c in tag:
		if c not in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789": return "Use A–Z and 0–9 in your tag."
	for row in seed_rows:
		if str(row.tag).to_upper()==tag: return "That tag already belongs to "+str(row.name)+"."
		if str(row.name).to_lower()==title.to_lower(): return "That club already exists."
	return ""

func found_club(title:String,tag:String,region:String,slot:int)->String:
	title=title.strip_edges()
	tag=tag.strip_edges().to_upper()
	var error:=club_error(title,tag,region)
	if not error.is_empty(): return error
	if not fresh(seed_rows.size(),slot,{"name":title,"tag":tag,"region":region}):
		return "Cannot save this club. Check free space and choose an empty slot."
	return ""

func fresh(team_index:int, slot:int=1, custom:Dictionary={}) -> bool:
	if not custom.is_empty():
		if team_index!=seed_rows.size() or not club_error(custom.name,custom.tag,custom.region).is_empty(): return false
	elif team_index<0 or team_index>=seed_rows.size(): return false
	if not Careers.available(slot):
		return false
	if save_failed and not save_game():
		return false
	var previous := data
	var previous_rng:int = rng.state
	data={"champion_pool":3,"year":2026,"week":0,"club":team_index,"cash":4000000,"teams":[],"players":[],"market":[],"youth":[],"schedule":[],"history":[],"plan":0,"rerolled":false,"champions":[],"stage":"Regional","playoff":[],"pending":{},"opponent_plans":{},"last_training":[]}
	for row in seed_rows:
		var team_row:Dictionary={"tag":row.tag,"name":row.name,"region":row.region,"roster":[],"bench":[],"wins":0,"losses":0}
		for role in range(5):
			var n:String=str(row.roster[role])
			var base:int=int(row.base)
			if n.begins_with("Vacant"): base=63
			if n in ["Chovy","Faker","Keria","Ruler","Bin","Knight","Zeus","Caps","Viper","Canyon","Gumayusi"]: base+=4
			var id:int=add_player(n,role,base,rng.randi_range(20,27),data.teams.size(),false)
			var used:Dictionary={}
			for starter in team_row.roster:
				used[player(int(starter)).champion]=true
			player(id).champion=Champions.next_free(role,player(id).champion,used,id)
			team_row.roster.append(id)
		data.teams.append(team_row)
	if not custom.is_empty():
		# Vacancies are position markers only. They are never player records.
		data.teams.append({"name":custom.name,"tag":custom.tag,"region":custom.region,"custom":true,
			"roster":[-1,-1,-1,-1,-1],"bench":[],"wins":0,"losses":0})
	data.staff={}
	seed_market()
	create_market(20)
	youth_intake()
	build_schedule()
	if not _write(slot):
		data = previous
		rng.state = previous_rng
		return false
	_activate(slot)
	return true

func add_player(n:String,role:int,base:int,age:int,club:int,prospect:bool)->int:
	var ratings:Dictionary={}
	for k in COMMON+SPECIAL[role]:
		ratings[k]=clampi(base+rng.randi_range(-8,8),35,99)
	var id:int=data.players.size()
	var p:Dictionary={"id":id,"name":n,"role":role,"ratings":ratings,"age":age,"team":club,"potential":clampi(base+rng.randi_range(4,22),65,99),"trainer":TRAITS[rng.randi_range(0,2)],"salary":maxi(25000,base*base*45),"years":rng.randi_range(1,3),"prospect":prospect,"form":0,"training":SPECIAL[role][0],"champion":Champions.preferred(role,n),"stats":{"games":0,"kills":0,"deaths":0,"assists":0,"cs":0,"wards":0,"damage":0,"gold":0}}
	ensure_potential_tag(p)
	data.players.append(p)
	return id

# Scouting reports are fixed, imperfect estimates, not the training ceiling.
# Use a separate deterministic hash, so reading or migrating a report never
# advances the career RNG or changes a player's actual development limit.
const POTENTIAL_TAGS=["No standout projection","Showing great potential","Exciting prospect","Has potential to be special"]

func ensure_potential_tag(p:Dictionary)->bool:
	var existing=int(p.get("potential_tag",-1))
	if existing>=0 and existing<POTENTIAL_TAGS.size(): return false
	var signature:="%s:%s:%s:%s:potential-report-v1"%[str(int(p.id)),str(p.name),str(int(p.potential)),str(p.ratings)]
	var roll:int=signature.sha256_text().substr(0,8).hex_to_int()%100
	var error:int=0
	if roll>=95: error=5
	elif roll>=90: error=-5
	elif roll>=80: error=3
	elif roll>=70: error=-3
	var estimate:=clampi(int(p.potential)+error,0,100)
	p.potential_tag=3 if estimate>=91 else (2 if estimate>=86 else (1 if estimate>=80 else 0))
	return true

func potential_tag(p:Dictionary)->String:
	ensure_potential_tag(p)
	return POTENTIAL_TAGS[int(p.potential_tag)]

func new_handle()->String:
	return Handles.generate(data.players.size(),Handles.taken(data.players),int(data.club)+1)

func rename_player(id:int,value:String)->String:
	if id<0 or id>=data.players.size(): return "Player unavailable."
	var p:=player(id)
	if int(p.team)!=int(data.club) and not data.youth.has(id) and not data.market.has(id):
		return "Choose a player in your squad, academy or free agents."
	var handle:=value.strip_edges()
	if handle.length()<1 or handle.length()>16 or Handles.placeholder(handle):
		return "Choose a unique nickname between 1 and 16 characters."
	for i in range(handle.length()):
		var c:=handle.unicode_at(i)
		if c<32 or (c>=127 and c<=159) or c in [8203,8204,8205,8232,8233,65279] or (c>=8234 and c<=8238) or (c>=8294 and c<=8297):
			return "Please use visible characters."
	if Handles.taken(data.players,id).has(handle.to_lower()):
		return "That nickname is already taken."
	var old:=str(p.name)
	if old!=handle:
		p.name=handle
		Handles.sync_names(data,{id:old})
		pending_match=data.pending.duplicate(true)
	save_game()
	return ""

func player(id:int)->Dictionary:
	return data.players[id]

func overall(p:Dictionary)->int:
	var total:float=0
	var weights:float=0
	for k in COMMON+SPECIAL[int(p.role)]:
		var w:float=1.35 if k in SPECIAL[int(p.role)] else 1.0
		total+=float(p.ratings[k])*w
		weights+=w
	return roundi(total/weights)

func team()->Dictionary:
	return data.teams[int(data.club)]

func starters()->Array:
	return team().roster.filter(func(id):return int(id)>=0)

func roster_ready()->bool:
	return not team().roster.has(-1)

func contracted()->Array:
	return starters()+team().bench

func vacancy()->int:
	return team().roster.find(-1)

func busy()->bool:
	return not data.pending.is_empty() or not data.get("draft",[]).is_empty()

func hire_staff(role:int,rank:int)->String:
	if busy(): return "Finish or reset the draft or match first."
	if role not in range(8) or rank not in range(3): return "Unavailable."
	var offer:=Staff.candidate(data,role,rank)
	var old:=Staff.member(data,role)
	if old.get("name","")==offer.name and int(old.get("rank",-1))==rank: return "Already employed."
	if int(data.cash)<int(offer.fee): return "Insufficient cash for the signing fee."
	if not data.has("staff"): data.staff={}
	data.staff[Staff.ROLES[role]]=offer
	data.cash=int(data.cash)-int(offer.fee)
	save_game()
	return "%s joined your staff."%offer.name

func dismiss_staff(role:int)->String:
	if busy() or role not in range(8) or Staff.member(data,role).is_empty(): return "Unavailable."
	var name_before:String=Staff.member(data,role).name
	data.staff.erase(Staff.ROLES[role])
	save_game()
	return name_before+" left your staff."

func reports_left()->int:
	return maxi(0,Staff.effect(data,Staff.SCOUT)-data.get("scouted",[]).size())

func scout_prospect(role:int)->String:
	if busy() or role not in range(5) or reports_left()<1: return "No scouting reports available."
	var base:=rng.randi_range(65,79)+Staff.strength(data,Staff.SCOUT)
	var id:=add_player(new_handle(),role,base,rng.randi_range(17,19),-1,true)
	if not data.has("scouted"): data.scouted=[]
	data.scouted.append(id)
	data.youth.append(id)
	save_game()
	return "Scouted %s for %s. Available in Academy."%[player(id).name,ROLES[role]]

func seed_market():
	# Historical pros without a starter slot in this scenario, not claims about real-world contracts.
	var names=[["Flandre",0],["Pyosik",1],["APA",2],["Zven",3],["Ghost",3],["Trymbi",4],["Oscarinin",0],["Juhan",1],["Humanoid",2],["Crownshot",3],["Hang",4],["SofM",1],["Rekkles",4],["Perkz",2],["Odoamne",0],["Jankos",1],["Doublelift",3]]
	var used:Dictionary={}
	for p in data.players: used[str(p.name).to_lower()]=true
	for item in names:
		if used.has(str(item[0]).to_lower()): continue
		data.market.append(add_player(str(item[0]),int(item[1]),rng.randi_range(72,85),rng.randi_range(24,30),-1,false))

func create_market(count:int):
	for i in range(count):
		var role:int=i%5
		var id:int=add_player(new_handle(),role,rng.randi_range(65,86),rng.randi_range(20,29),-1,false)
		data.market.append(id)

func youth_intake():
	data.youth=[]
	data.rerolled=false
	for i in range(8):
		var base:int=rng.randi_range(60,73)
		if rng.randf()<0.16: base=rng.randi_range(75,84)
		var id:int=add_player(new_handle(),i%5,base,rng.randi_range(17,19),-1,true)
		data.youth.append(id)

func intake_open()->bool:
	var found:Array=data.get("scouted",[])
	return data.youth.size()-found.size()>=8 and not bool(data.rerolled)

func reroll_youth()->String:
	if busy(): return "Finish the current fixture first."
	if bool(data.rerolled): return "Reroll already used this season."
	if not intake_open(): return "Reroll before signing a prospect."
	youth_intake()
	data.youth.append_array(data.get("scouted",[]))
	data.rerolled=true
	save_game()
	return "Fresh shortlist generated."

func signing_fee(p:Dictionary)->int:
	return Staff.discounted(data,int(p.salary)*2/10)

func sign(id:int)->String:
	if busy(): return "Finish the current fixture first."
	if not data.market.has(id) and not data.youth.has(id): return "Player is unavailable."
	var p:Dictionary=player(id)
	var role:=int(p.role)
	var starting:bool=int(team().roster[role])<0
	if not starting and team().bench.size()>=5: return "Bench full (five reserves)."
	var fee:=signing_fee(p)
	if int(data.cash)<fee: return "Insufficient cash."
	data.cash=int(data.cash)-fee
	p.team=int(data.club)
	p.years=2
	p.prospect=false
	if starting:
		var used:Dictionary={}
		for starter in starters(): used[player(int(starter)).champion]=true
		p.champion=Champions.next_free(role,p.champion,used,id)
		team().roster[role]=id
	else:
		team().bench.append(id)
	data.market.erase(id)
	data.youth.erase(id)
	save_game()
	return "%s signed on a two-year deal." % p.name if not starting else "%s signed as your starting %s."%[p.name,ROLES[role]]

func promote(id:int)->String:
	if busy(): return "Finish the current fixture first."
	if not team().bench.has(id): return "Not a reserve."
	var role:int=int(player(id).role)
	var old:int=int(team().roster[role])
	var used:Dictionary={}
	for starter in starters():
		if int(starter)!=old: used[player(int(starter)).champion]=true
	player(id).champion=Champions.next_free(role,player(id).champion,used,id)
	team().roster[role]=id
	team().bench.erase(id)
	if old>=0: team().bench.append(old)
	save_game()
	return "Starting lineup updated."

func release(id:int)->String:
	if busy(): return "Finish the current fixture first."
	if not team().bench.has(id): return "Move the player to the bench first."
	var p:Dictionary=player(id)
	var fee:int=int(p.salary)*int(p.years)/3
	if int(data.cash)<fee: return "Insufficient funds for release."
	data.cash=int(data.cash)-fee
	p.team=-1
	team().bench.erase(id)
	data.market.append(id)
	save_game()
	return "Player released."

func renew(id:int)->String:
	if busy(): return "Finish the current fixture first."
	var p:Dictionary=player(id)
	if int(p.team)!=int(data.club): return "Not your player."
	var fee:=Staff.discounted(data,int(p.salary)/10)
	if int(data.cash)<fee: return "Insufficient funds."
	if int(p.years)>=4: return "Contract already long-term."
	data.cash=int(data.cash)-fee
	p.years=int(p.years)+1
	save_game()
	return "Contract extended."

# Everyone is on Auto unless explicitly given an individual focus in this version.
# The historical training field alone is not an override.
func focus(p:Dictionary)->String:
	var role:=int(p.role)
	var cap:=int(p.potential)
	var fixed:=str(p.get("manual_focus",""))
	if fixed in p.ratings and int(p.ratings[fixed])<cap: return fixed
	var skill:=""
	var best:float=-INF
	for key in SPECIAL[role]+COMMON:
		var gap:int=cap-int(p.ratings[key])
		if gap<=0: continue
		var priority:float=gap*(1.35 if key in SPECIAL[role] else 1.0)
		if priority>best:
			best=priority
			skill=key
	return skill

func assign_focus(id:int,key:String):
	var p:=player(id)
	if int(p.team)!=int(data.club): return
	if key!="" and p.ratings.has(key) and int(p.ratings[key])<int(p.potential):
		p.manual_focus=key
	else: p.erase("manual_focus")
	var target:=focus(p)
	if target!="": p.training=target
	save_game()

func auto_all():
	for id in contracted():
		var p:=player(int(id))
		p.erase("manual_focus")
		var target:=focus(p)
		if target!="": p.training=target
	save_game()

func train():
	data.last_training=[]
	for raw in contracted():
		var p:Dictionary=player(int(raw))
		var key:=focus(p)
		if key.is_empty(): continue
		p.training=key
		var rate:float=0.58 if p.trainer=="Exceptional trainer" else (0.32 if p.trainer=="Average trainer" else 0.13)
		if int(p.age)>28: rate*=0.5
		rate+=Staff.effect(data,Staff.TRAINER)*.01
		if rng.randf()<rate and int(p.ratings[key])<int(p.potential):
			p.ratings[key]=mini(int(p.potential),int(p.ratings[key])+(2 if p.trainer=="Exceptional trainer" and rng.randf()<0.25 else 1))
			data.last_training.append("%s improved %s to %d" % [p.name,key,p.ratings[key]])
		if int(p.ratings[key])>=int(p.potential): p.erase("manual_focus")
		var next:=focus(p)
		if next!="": p.training=next

func build_schedule():
	var weeks:Array=[]
	for region in REGIONS:
		var ids:Array=[]
		for i in range(data.teams.size()):
			if data.teams[i].region==region: ids.append(i)
		if ids.size()%2==1: ids.append(-1)
		var count:int=ids.size()
		for round_index in range(count-1):
			for leg in range(2):
				var w:int=round_index+leg*(count-1)
				while weeks.size()<=w: weeks.append([])
				for i in range(count/2):
					var a:int=ids[i]
					var b:int=ids[count-1-i]
					if a>=0 and b>=0: weeks[w].append([a,b] if leg==0 else [b,a])
			var tail=ids.pop_back()
			ids.insert(1,tail)
	data.schedule=weeks
	data.week=0
	data.stage="Regional"
	data.playoff=[]
	for t in data.teams:
		t.wins=0
		t.losses=0

func standings(region:String)->Array:
	var ids:Array=[]
	for i in range(data.teams.size()):
		if region=="All" or data.teams[i].region==region: ids.append(i)
	ids.sort_custom(func(a,b):
		var x:Dictionary=data.teams[int(a)]
		var y:Dictionary=data.teams[int(b)]
		var xp:float=float(x.wins)/maxi(1,int(x.wins)+int(x.losses))
		var yp:float=float(y.wins)/maxi(1,int(y.wins)+int(y.losses))
		if is_equal_approx(xp,yp): return int(a)<int(b)
		return xp>yp)
	return ids

func fixtures()->Array:
	if data.is_empty() or data.stage=="Offseason": return []
	if data.stage=="World playoffs": return data.playoff
	if int(data.week)>=data.schedule.size(): return []
	return data.schedule[int(data.week)]

func next_opponent()->int:
	for pair in fixtures():
		if int(pair[0])==int(data.club): return int(pair[1])
		if int(pair[1])==int(data.club): return int(pair[0])
	return -1

func active_plan()->int:
	return int(data.opponent_plans.get(str(next_opponent()),data.plan))

func team_lineup(id:int)->Array:
	var result:Array=[]
	for raw in data.teams[id].roster:
		if int(raw)>=0: result.append(player(int(raw)).duplicate(true))
	return result

func fixture_seed(club:int,opp:int,plan:int)->int:
	return ("%s/%d/%d/%d/%d/%d"%[data.stage,int(data.year),int(data.week),club,opp,plan]).hash()

func previous_picks(id:int)->Array:
	for r in data.history:
		if int(r.a)==id or int(r.b)==id:
			var side:int=0 if int(r.a)==id else 1
			var picks:Array=[]
			for p in r.players[side]: picks.append(p.champion)
			return picks
	return []

func opponent_plan()->int:
	var opp:=next_opponent()
	if opp<0: return 0
	if not data.pending.is_empty(): return maxi(0,PLANS.find(str(data.pending.result.plans[1])))
	return fixture_seed(opp,int(data.club),91)%PLANS.size()

func draft_board()->Draft:
	var own:int=int(data.club)
	var opp:=next_opponent()
	if not roster_ready() or opp<0 or not data.pending.is_empty(): return null
	var left:=team_lineup(own)
	Staff.prep(data,left)
	var lead:=0
	for pair in fixtures():
		if int(pair[1])==own: lead=1
	var board:=Draft.new([left,team_lineup(opp)],[active_plan(),opponent_plan()],
		[previous_picks(own),previous_picks(opp)],fixture_seed(own,opp,active_plan()),lead)
	if not board.replay(data.get("draft",[])): return null
	return board

func checkpoint(board:Draft,manual:bool):
	data.draft=board.moves.duplicate(true)
	data.draft_manual=manual
	save_game()

func reset_draft():
	data.erase("draft")
	data.erase("draft_manual")
	save_game()

func preview_draft()->Array:
	if not data.pending.is_empty():
		var locked:Array=[]
		for p in data.pending.result.players[0]: locked.append(p.champion)
		return locked
	var board:=draft_board()
	if not board or not board.finish(): return []
	return board.picks[0]

func simulate(a:int,b:int,plan_a:int,plan_b:int,watch:bool)->Dictionary:
	var left:=team_lineup(a)
	var right:=team_lineup(b)
	var used:Dictionary={}
	var own_picks:=Champions.draft(left,right,plan_a,fixture_seed(a,b,plan_a),used,previous_picks(a))
	var other_picks:=Champions.draft(right,left,plan_b,fixture_seed(b,a,plan_b),used,previous_picks(b))
	for role in range(5):
		left[role].champion=own_picks[role]
		right[role].champion=other_picks[role]
	return MatchSim.play(left,right,plan_a,plan_b,rng.randi(),watch)

func prepare_match()->bool:
	var opp:int=next_opponent()
	if opp<0 or not roster_ready() or data.stage=="Offseason": return false
	if data.pending.is_empty():
		var board:=draft_board()
		if not board or not board.finish(): return false
		for side in range(2):
			for role in range(5):
				board.lineups[side][role].champion=board.picks[side][role]
		var result:Dictionary=MatchSim.play(board.lineups[0],board.lineups[1],board.plans[0],board.plans[1],rng.randi(),true)
		data.pending={"opponent":opp,"result":result,"bans":board.bans}
		data.erase("draft")
		data.erase("draft_manual")
		save_game()
	pending_match=data.pending.duplicate(true)
	return true

func record_game(a:int,b:int,r:Dictionary):
	var winner:int=a if int(r.winner)==0 else b
	if data.stage=="Regional":
		data.teams[winner].wins=int(data.teams[winner].wins)+1
		var loser:int=b if winner==a else a
		data.teams[loser].losses=int(data.teams[loser].losses)+1
	for side in range(2):
		var id:int=a if side==0 else b
		for role in range(5):
			var p:Dictionary=player(int(data.teams[id].roster[role]))
			var st:Dictionary=p.stats
			st.games=int(st.games)+1
			for k in ["kills","deaths","assists","cs","wards","damage","gold"]:
				st[k]=int(st.get(k,0))+int(r.players[side][role].get(k,0))
	data.history.push_front({"year":data.year,"stage":data.stage,"week":data.week,"a":a,"b":b,"winner":winner,"kills":r.kills,"duration":r.duration,"gold":r.gold,"players":r.players})
	if a==int(data.club) or b==int(data.club):
		var won:bool=winner==int(data.club)
		var sales:=Staff.sales(data,won)
		data.cash=int(data.cash)+(85000 if won else 35000)+sales
		data.last_sales=sales
		if data.pending.has("bans"): data.history.front().bans=data.pending.bans
	return winner

func settle_week(use_pending:bool=false):
	if data.is_empty() or data.stage=="Offseason" or not roster_ready(): return
	if next_opponent()>=0 and not use_pending: return
	if next_opponent()>=0 and data.pending.is_empty(): return
	data.last_sales=0
	var winners:Array=[]
	for pair in fixtures():
		var a:int=int(pair[0])
		var b:int=int(pair[1])
		var result:Dictionary
		if a==int(data.club) or b==int(data.club):
			if data.pending.is_empty(): return
			var other:int=b if a==int(data.club) else a
			winners.append(record_game(int(data.club),other,data.pending.result))
		else:
			result=simulate(a,b,rng.randi_range(0,6),rng.randi_range(0,6),false)
			winners.append(record_game(a,b,result))
	data.pending={}
	pending_match={}
	train()
	var salary:int=0
	for id in contracted(): salary+=int(player(int(id)).salary)
	var wages:=Staff.pay(data)
	var sponsorship:=Staff.effect(data,Staff.PR)
	data.cash=int(data.cash)+55000-int(salary/52)+sponsorship-wages
	data.staff_net=sponsorship+int(data.last_sales)-wages
	data.week=int(data.week)+1
	if data.stage=="Regional" and int(data.week)>=data.schedule.size():
		var qualified:Array=[]
		var thirds:Array=[]
		for region in REGIONS:
			var sorted:Array=standings(region)
			qualified.append_array(sorted.slice(0,2))
			thirds.append(sorted[2])
		thirds.sort_custom(func(a,b):
			var x:Dictionary=data.teams[int(a)]
			var y:Dictionary=data.teams[int(b)]
			return float(x.wins)/maxi(1,int(x.wins)+int(x.losses))>float(y.wins)/maxi(1,int(y.wins)+int(y.losses)))
		qualified.append_array(thirds.slice(0,4))
		data.stage="World playoffs"
		data.playoff=pair_bracket(qualified)
	elif data.stage=="World playoffs":
		if winners.size()==1:
			data.champions.append({"year":data.year,"team":winners[0]})
			if int(winners[0])==int(data.club): data.cash=int(data.cash)+1500000
			data.stage="Offseason"
			data.playoff=[]
		else: data.playoff=pair_bracket(winners)
	save_game()

func pair_bracket(ids:Array)->Array:
	var result:Array=[]
	for i in range(ids.size()/2): result.append([ids[i],ids[ids.size()-1-i]])
	return result

func finish_pending():
	if not data.pending.is_empty(): settle_week(true)

func new_season():
	if data.stage!="Offseason": return
	data.year=int(data.year)+1
	for t in data.teams:
		for id in t.roster+t.bench:
			if int(id)<0: continue
			var p:Dictionary=player(int(id))
			p.age=int(p.age)+1
			p.years=maxi(0,int(p.years)-1)
			if int(p.years)==0:
				if int(p.team)==int(data.club):
					# Keep the lineup legal; expired deals become one-year bridge contracts.
					p.salary=roundi(float(p.salary)*1.12)
				p.years=1
			if int(p.age)>29 and rng.randf()<0.35:
				var k:String=COMMON[rng.randi_range(0,COMMON.size()-1)]
				p.ratings[k]=maxi(35,int(p.ratings[k])-1)
	data.cash=int(data.cash)+1000000
	create_market(10)
	data.erase("scouted")
	youth_intake()
	build_schedule()
	save_game()

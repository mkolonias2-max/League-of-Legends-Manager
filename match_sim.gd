extends RefCounted

# Seeded, role-aware event model. The same results drive instant and broadcast matches.
const Champions=preload("res://champions.gd")
const LANES=["top lane","mid lane","bot lane","river"]
const PLAN_NAMES=["Balanced","Early aggression","Scale late","Objective control","Split push","Protect ADC","Play through mid"]

static func rating(p:Dictionary,k:String)->float:
	return float(p.ratings.get(k,65))

static func avg(p:Dictionary,keys:Array)->float:
	var sum:float=0
	for k in keys: sum+=rating(p,str(k))
	return sum/maxi(1,keys.size())

static func team_mean(team:Array,keys:Array)->float:
	var sum:float=0
	for p in team: sum+=avg(p,keys)
	return sum/maxi(1,team.size())

static func chance(diff:float)->float:
	return clampf(1.0/(1.0+exp(-diff/13.0)),0.10,0.90)

static func choose_side(rng:RandomNumberGenerator,diff:float)->int:
	return 0 if rng.randf()<chance(diff) else 1

static func team_gold(ps:Array,side:int)->int:
	var total:int=0
	for p in ps[side]: total+=int(p.gold)
	return total

static func lane_power(team:Array,role:int,minute:int)->float:
	var p:Dictionary=team[role]
	var core:float=avg(p,["Mechanics","Decision Making","Consistency","Mental"])
	if role==0:
		return core*0.42+avg(p,["Farming","Trading","Weakside Play","Wave Control"])*0.43+avg(p,["Split Pushing","Frontlining","Teleport Usage"])*0.15
	if role==2:
		return core*0.40+avg(p,["Farming","Trading","Wave Control"])*0.45+avg(p,["Roaming","Burst Execution","Skirmishing"])*0.15
	var support:Dictionary=team[4]
	var scaling:float=rating(p,"Late-Game Carrying") if minute>=22 else rating(p,"Farming")
	return core*0.25+avg(p,["Farming","Positioning","Kiting","DPS Output"])*0.36+avg(support,["ADC Protection","Engage","Warding","Mechanics"])*0.24+scaling*0.15

static func jungle_power(team:Array)->float:
	var j:Dictionary=team[1]
	return avg(j,["Jungle Farming","Pathing","Ganking","Counter-Jungling","Mechanics","Decision Making"])*0.8+avg(j,["Communication","Adaptability"])*0.2

static func fight_power(team:Array,minute:int)->float:
	var adc:Dictionary=team[3]
	var sup:Dictionary=team[4]
	var top:Dictionary=team[0]
	var mid:Dictionary=team[2]
	var j:Dictionary=team[1]
	var common:float=team_mean(team,["Teamfighting","Mechanics","Decision Making","Communication","Mental","Adaptability"])
	var carry:float=avg(adc,["Positioning","Kiting","DPS Output","Late-Game Carrying"])
	var protection:float=avg(sup,["ADC Protection","Engage","Shotcalling"])
	var frontline:float=avg(top,["Frontlining","Teleport Usage"])
	var burst:float=avg(mid,["Burst Execution","Skirmishing","Roaming"])
	var setup:float=avg(j,["Ganking","Pathing","Objective Control"])
	return common*0.42+carry*(0.17 if minute>=22 else 0.13)+protection*0.13+frontline*0.09+burst*0.10+setup*0.09

static func objective_power(team:Array)->float:
	return avg(team[1],["Objective Control","Smite Control","Pathing"])*0.42+avg(team[4],["Warding","Vision Denial","Shotcalling","Roaming"])*0.24+rating(team[3],"Objective Damage")*0.18+team_mean(team,["Decision Making","Communication"])*0.16

static func plan_bonus(plan:int,minute:int,lane:int,kind:String)->float:
	if plan==1 and minute<15: return 5.0
	if plan==2 and minute>=24: return 6.0
	if plan==2 and minute<12: return -2.0
	if plan==3 and kind=="objective": return 7.0
	if plan==4 and lane==0 and minute>=14: return 7.0
	if plan==5 and (lane==2 or kind=="fight"): return 5.0
	if plan==6 and lane==1: return 7.0
	return 0.0

static func make_players(teams:Array,rng:RandomNumberGenerator)->Array:
	var ps:Array=[[],[]]
	var used:Dictionary={}
	for side in range(2):
		for role in range(5):
			var p:Dictionary=teams[side][role]
			var pick:=Champions.next_free(role,str(p.get("champion","")),used,rng.randi_range(0,Champions.pools[role].size()-1))
			used[pick]=true
			ps[side].append({"id":p.id,"name":p.name,"role":role,"champion":pick,"kills":0,"deaths":0,"assists":0,"cs":0,"wards":0,"damage":0,"gold":500})
	return ps

static func kill_event(ps:Array,teams:Array,rng:RandomNumberGenerator,side:int,lane:int,group:bool,ledger:Array,dead:Dictionary)->String:
	var roles:Array=[0,1] if lane==0 else ([2,1] if lane==1 else ([3,4,1] if lane==2 else [0,1,2,3,4]))
	if group: roles=[0,1,2,3,4]
	var killer:int=int(roles[rng.randi_range(0,roles.size()-1)])
	if group and rng.randf()<0.45: killer=3
	var victim:int=int(roles[rng.randi_range(0,roles.size()-1)])
	if victim==3 and rng.randf()<rating(teams[1-side][4],"ADC Protection")/175.0: victim=4
	# A player can be taken down only once per encounter. Avoid dead
	# attackers on the return kill and keep the credited assistants.
	while dead.has(side*5+killer): killer=(killer+1)%5
	while dead.has((1-side)*5+victim): victim=(victim+1)%5
	dead[(1-side)*5+victim]=true
	var assists:Array=[]
	var a:Dictionary=ps[side][killer]
	var b:Dictionary=ps[1-side][victim]
	a.kills=int(a.kills)+1
	a.gold=int(a.gold)+300
	a.damage=int(a.damage)+rng.randi_range(500,1200)
	b.deaths=int(b.deaths)+1
	for role in roles:
		if int(role)!=killer and not dead.has(5*side+int(role)) and rng.randf()<(0.72 if group else 0.46):
			assists.append(5*side+int(role))
			var assist:Dictionary=ps[side][int(role)]
			assist.assists=int(assist.assists)+1
			assist.gold=int(assist.gold)+75
			assist.damage=int(assist.damage)+rng.randi_range(150,500)
	ledger.append([5*side+killer,5*(1-side)+victim,assists])
	return "%s eliminates %s" % [a.name,b.name]

static func frame(minute:int,ps:Array,kills:Array,towers:Array,dragons:Array,barons:Array,lane_towers:Array,pressure:Array,event:String,kind:String,side:int,lane:int)->Dictionary:
	return {"time":minute*60,"players":ps.duplicate(true),"kills":kills.duplicate(),"gold":[team_gold(ps,0),team_gold(ps,1)],"towers":towers.duplicate(),"dragons":dragons.duplicate(),"barons":barons.duplicate(),"lane_towers":lane_towers.duplicate(true),"pressure":pressure.duplicate(),"event":event,"kind":kind,"side":side,"lane":lane}

static func play(a:Array,b:Array,plan_a:int,plan_b:int,seed_value:int,with_timeline:bool=true)->Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var teams:Array=[a,b]
	var plans:Array=[plan_a,plan_b]
	var ps:Array=make_players(teams,rng)
	var left:=Champions.modifiers(ps[0],plan_a)
	var right:=Champions.modifiers(ps[1],plan_b)
	var timeline:Array=[]
	var kills:Array=[0,0]
	var towers:Array=[0,0]
	var dragons:Array=[0,0]
	var barons:Array=[0,0]
	var lane_towers:Array=[[0,0,0],[0,0,0]]
	var pressure:Array=[0.0,0.0,0.0]
	var variance:Array=[0.0,0.0]
	for side in range(2):
		var consistency:float=team_mean(teams[side],["Consistency","Mental"])
		var pool:float=team_mean(teams[side],["Champion Pool","Adaptability"])
		variance[side]=rng.randfn(0,clampf((100.0-consistency)/7.0,1.3,8.0))+(pool-75.0)*0.12
	if with_timeline: timeline.append(frame(0,ps,kills,towers,dragons,barons,lane_towers,pressure,"Champions leave the fountain","start",-1,3))
	var winner:int=-1
	var duration:int=0
	for minute in range(1,47):
		duration=minute
		for side in range(2):
			for role in range(5):
				var player:Dictionary=teams[side][role]
				var stats:Dictionary=ps[side][role]
				var farm_key:String="Jungle Farming" if role==1 else "Farming"
				var farm:float=rating(player,farm_key)
				var cs:int=roundi(clampf(4.0+farm*0.065+rng.randfn(0,1.25),2.0,13.0))
				if role==1: cs=maxi(2,cs-2)
				if role==4: cs=rng.randi_range(0,2)
				if minute<3: cs=maxi(0,cs-3)
				var ward:int=1 if rng.randf()<(rating(player,"Warding")/80.0 if role==4 else 0.15+rating(player,"Decision Making")*0.002) else 0
				stats.cs=int(stats.cs)+cs
				stats.wards=int(stats.wards)+ward
				stats.gold=int(stats.gold)+95+cs*20+(60 if role==4 else 0)
				var dmg:float=avg(player,["Mechanics","Teamfighting"])
				if role==3: dmg=avg(player,["DPS Output","Kiting"])
				stats.damage=int(stats.damage)+roundi(maxf(15,dmg*3.1+rng.randfn(0,90)))
		var gold_diff:float=float(team_gold(ps,0)-team_gold(ps,1))/1200.0
		var form:float=float(variance[0])-float(variance[1])
		var lane:int=rng.randi_range(0,2)
		var role:int=[0,2,3][lane]
		var lane_diff:float=lane_power(a,role,minute)-lane_power(b,role,minute)
		var phase:float=clampf((minute-12.0)/10.0,0.0,1.0)
		var tempo:float=lerpf(left.early-right.early,left.late-right.late,phase)
		var jdiff:float=jungle_power(a)-jungle_power(b)+left.jungle-right.jungle
		var fight_diff:float=fight_power(a,minute)-fight_power(b,minute)+left.fight-right.fight+tempo
		var obj_diff:float=objective_power(a)-objective_power(b)+left.objectives-right.objectives
		lane_diff+=left.lanes[lane]-right.lanes[lane]+tempo
		if lane!=1 and minute>=12: lane_diff+=left.split-right.split
		lane_diff+=form+gold_diff*0.45+plan_bonus(plan_a,minute,lane,"lane")-plan_bonus(plan_b,minute,lane,"lane")
		pressure[lane]=clampf(float(pressure[lane])*0.85+lane_diff*0.028+rng.randfn(0,0.16),-1.0,1.0)
		var event:String="Farming and vision control in "+str(LANES[lane])
		var kind:String="farm"
		var side:int=-1
		var roll:float=rng.randf()
		var ledger:Array=[]
		var dead:Dictionary={}
		var objective:bool=minute>=5 and minute%5==0
		if objective:
			var diff:float=obj_diff+fight_diff*0.35+form+gold_diff+plan_bonus(plan_a,minute,3,"objective")-plan_bonus(plan_b,minute,3,"objective")
			side=choose_side(rng,diff)
			lane=3
			if minute>=23 and minute%10==0:
				barons[side]=int(barons[side])+1
				kind="baron"
				event="Baron secured"
			else:
				dragons[side]=int(dragons[side])+1
				kind="dragon"
				event="Dragon secured"
			for p in ps[side]: p.gold=int(p.gold)+100
			if roll<0.7:
				var desc:String=kill_event(ps,teams,rng,side,lane,true,ledger,dead)
				kills[side]=int(kills[side])+1
				event+=" • "+desc
		elif minute>=12 and roll<0.38:
			kind="fight"
			var diff:float=fight_diff+form+gold_diff+float(dragons[0]-dragons[1])*1.8+plan_bonus(plan_a,minute,lane,"fight")-plan_bonus(plan_b,minute,lane,"fight")
			side=choose_side(rng,diff)
			var n:int=rng.randi_range(1,3)
			for i in range(n):
				event=kill_event(ps,teams,rng,side,lane,true,ledger,dead)
				kills[side]=int(kills[side])+1
			if rng.randf()<0.48:
				kill_event(ps,teams,rng,1-side,lane,true,ledger,dead)
				kills[1-side]=int(kills[1-side])+1
			event="Teamfight: "+event
		elif minute>=3 and roll<0.47:
			kind="gank" if rng.randf()<0.48 else "kill"
			side=choose_side(rng,lane_diff+(jdiff*0.58 if kind=="gank" else 0.0))
			event=kill_event(ps,teams,rng,side,lane,false,ledger,dead)
			kills[side]=int(kills[side])+1
		elif minute>=7 and roll<0.86:
			side=choose_side(rng,lane_diff+float(pressure[lane])*8.0)
			if int(lane_towers[side][lane])<3:
				lane_towers[side][lane]=int(lane_towers[side][lane])+1
				towers[side]=int(towers[side])+1
				kind="tower"
				event="Turret destroyed in "+str(LANES[lane])
				for p in ps[side]: p.gold=int(p.gold)+125
			else:
				kind="push"
				event="Inhibitor pressure in "+str(LANES[lane])
		var encounter:Dictionary={}
		if with_timeline and kind in ["fight","baron","dragon"]:
			encounter={"kind":kind,"side":side,"lane":lane,"eliminations":ledger}
		var advantage:float=fight_diff+form+float(team_gold(ps,0)-team_gold(ps,1))/1000.0+float(towers[0]-towers[1])*2.4+float(barons[0]-barons[1])*4.0+float(dragons[0]-dragons[1])*1.5
		if minute>=25:
			var leader:int=0 if advantage>=0 else 1
			var end_prob:float=clampf(0.06+float(minute-25)*0.024+absf(advantage)*0.004,0.05,0.88)
			if (int(towers[leader])>=6 and rng.randf()<end_prob) or minute==46:
				winner=choose_side(rng,advantage+float(towers[0]-towers[1])*2.0)
				if minute<46 and int(towers[winner])<5: winner=leader
				towers[winner]=9
				lane_towers[winner]=[3,3,3]
				event="Nexus destroyed — victory"
				kind="nexus"
				side=winner
				lane=3
		if with_timeline: timeline.append(frame(minute,ps,kills,towers,dragons,barons,lane_towers,pressure,event,kind,side,lane))
		if not encounter.is_empty(): timeline.back()["encounter"]=encounter
		if winner>=0: break
	return {"winner":winner,"duration":duration,"kills":kills,"gold":[team_gold(ps,0),team_gold(ps,1)],"towers":towers,"dragons":dragons,"barons":barons,"players":ps,"timeline":timeline,"plans":[PLAN_NAMES[plans[0]],PLAN_NAMES[plans[1]]]}

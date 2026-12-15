extends RefCounted

# A frame-level model; no resetting the existing score or replaying completed frames.
static func strength(skills:Array)->float:
	var weights=[1.15,1.3,1.2,0.9,1.15,0.65,0.55,1.0,1.05,0.8,1.0]
	var total=0.0
	var weight=0.0
	for i in range(mini(skills.size(),weights.size())):
		total+=float(skills[i])*float(weights[i])
		weight+=float(weights[i])
	return total/maxf(1.0,weight)

static func log_odds(p:float)->float:
	var safe=clampf(p,0.001,0.999)
	return log(safe/(1.0-safe))

static func frame_probability(a:Array,b:Array)->float:
	return clampf(1.0/(1.0+exp(-(strength(a)-strength(b))*0.22)),0.08,0.92)

# A live frame uses its actual points, points remaining and the current visit.
static func live_probability(base:float,score:Array,remaining:int,phase:int,striker:int,visit:int,snookered:bool,free_ball:bool,shots:int,timed:bool=false,time_left:float=600.0)->float:
	var lead=int(score[0])-int(score[1])
	var available=maxi(0,remaining)
	if timed and time_left<=0.0 and lead!=0: return 1.0 if lead>0 else 0.0
	if timed:
		available=mini(available,ceili(maxf(0.0,time_left)*0.45)+7)
	if free_ball: available+=8
	if available==0: return (1.0 if lead>0 else 0.0) if lead!=0 else base
	if phase==7 and absi(lead)>7: return 1.0 if lead>0 else 0.0
	var need=ceili(float(maxi(0,absi(lead)-available))/float(maxi(4,phase)))
	if need>=4: return 1.0 if lead>0 else 0.0
	var visit_edge=0.0
	if shots>0:
		visit_edge=(0.10+minf(0.45,float(visit)*0.009))*(1.0 if striker==0 else -1.0)
		if snookered: visit_edge=-0.25 if striker==0 else 0.25
		elif free_ball: visit_edge+=0.18 if striker==0 else -0.18
	var uncertainty=maxf(4.0,float(available)*0.29)
	var odds=log_odds(base)+float(lead)/uncertainty+visit_edge
	var p=clampf(1.0/(1.0+exp(-clampf(odds,-15.0,15.0))),0.001,0.999)
	if need>0:
		var upset=clampf(0.075*pow(0.22,float(need-1)),0.001,0.075)
		p=maxf(p,1.0-upset) if lead>0 else minf(p,upset)
	return p

# Exact race-to-target probability with independent future frame outcomes.
# Completed frames already reduce the number of frames each side still needs.
static func race_probability(a_needed:int,b_needed:int,p:float)->float:
	if a_needed<=0: return 1.0
	if b_needed<=0: return 0.0
	var row:Array=[]
	for j in range(b_needed+1): row.append(1.0)
	for i in range(1,a_needed+1):
		row[0]=0.0
		for j in range(1,b_needed+1):
			row[j]=p*float(row[j])+(1.0-p)*float(row[j-1])
	return float(row[b_needed])

static func match_probability(frames:Array,target:int,base:float,live:bool,current:float)->float:
	var a=target-int(frames[0])
	var b=target-int(frames[1])
	if a<=0 or b<=0: return 1.0 if a<=0 else 0.0
	if live:
		return current*race_probability(a-1,b,base)+(1.0-current)*race_probability(a,b-1,base)
	return race_probability(a,b,base)

static func simulate(frames:Array,target:int,base:float,live:bool,current:float,rng:RandomNumberGenerator)->Array:
	var result=[int(frames[0]),int(frames[1])]
	if maxi(result[0],result[1])>=target: return result
	if live:
		result[0 if rng.randf()<current else 1]+=1
	while maxi(result[0],result[1])<target:
		result[0 if rng.randf()<base else 1]+=1
	return result

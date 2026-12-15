extends RefCounted

# Reconcile a portable career without using the match RNG. Only active data changes.
# Completed games remain a record of what actually happened in the original save.
const C=preload("res://champions.gd")

static func canonical(pick:String)->String:
	return "Nunu" if pick=="Nunu & Willump" else pick

static func repair(rows:Array)->bool:
	# Reserve *all* legal choices first, even legal picks after a retired ban.
	var seen:Dictionary={}
	var used:Dictionary={}
	var replace_rows:Array=[]
	for p in rows:
		if not p is Dictionary or not p.get("champion") is String: return false
		if typeof(p.get("role")) not in [TYPE_INT,TYPE_FLOAT] or p.role!=int(p.role) or int(p.role) not in range(5): return false
		var role:=int(p.role)
		var pick:=canonical(str(p.champion))
		if pick.is_empty() or seen.has(pick): return false
		seen[pick]=true
		if C.profiles[role].has(pick):
			p.champion=pick
			used[pick]=true
		else:
			replace_rows.append(p)
	for p in replace_rows:
		var role:=int(p.role)
		var preferred:=C.preferred(role,str(p.get("name",p.champion)))
		var pick:=C.next_free(role,preferred,used,absi(str(p.champion).hash()))
		if pick.is_empty(): return false
		p.champion=pick
		used[pick]=true
	return true

static func migrate(career:Dictionary)->bool:
	for t in career.teams:
		var rows:Array=[]
		for id in t.roster:
			if id>=0: rows.append(career.players[id])
		if not repair(rows): return false
	for p in career.players:
		if not p.champion is String: return false
		p.champion=canonical(p.champion)
		if not C.profiles[int(p.role)].has(p.champion):
			p.champion=C.preferred(int(p.role),p.name)
	if career.pending.is_empty(): return true
	var result:Dictionary=career.pending.result
	if not result.players is Array or result.players.size()!=2: return false
	var combined:Array=[]
	for side in result.players:
		if not side is Array or side.size()!=5: return false
		combined.append_array(side)
	var bans=career.pending.get("bans",[])
	if not bans is Array or bans.size() not in [0,2]: return false
	for side in bans:
		if not side is Array or side.size()!=5: return false
		for old in side:
			if not old is String: return false
			# Old completed ban lists contain names only, without the lane.
			var role:=absi(old.hash())%5
			for i in range(5):
				if C.profiles[i].has(canonical(old)):
					role=i
					break
			combined.append({"champion":old,"role":role})
	if not repair(combined): return false
	for s in range(bans.size()):
		for i in range(5): bans[s][i]=combined[10+s*5+i].champion
	for frame in result.timeline:
		if not frame is Dictionary or not frame.get("players") is Array or frame.players.size()!=2: return false
		for s in range(2):
			if not frame.players[s] is Array or frame.players[s].size()!=5: return false
			for i in range(5):
				if not frame.players[s][i] is Dictionary: return false
				frame.players[s][i].champion=result.players[s][i].champion
	return true

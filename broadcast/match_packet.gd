extends RefCounted

# A renderer receives just the fixture. The career, RNG and save directory stay private.
const Sequence = preload("res://combat/sequence.gd")

static func from_pending(league) -> Dictionary:
	var p: Dictionary = league.data.get("pending", {})
	if p.is_empty() or p.result.timeline.is_empty(): return {}
	var r: Dictionary = p.result
	var frames := []
	var previous: Dictionary = r.timeline[0]
	for f in r.timeline:
		var frame := {
			"time":int(f.time), "kind":f.kind, "side":int(f.side), "lane":int(f.lane),
			"headline":f.event, "kills":f.kills, "gold":f.gold, "towers":f.towers,
			"barons":f.barons, "dragons":f.dragons, "pressure":f.pressure,
			"laneTowers":f.lane_towers[0]+f.lane_towers[1],
			"players":f.players[0]+f.players[1],
			"encounter":"", "securedBy":-1, "seconds":0.0, "hp":[], "casts":[]
		}
		# A final contest and the winning push may occur in the same minute.
		var e := Sequence.build(f, previous)
		if not e.is_empty():
			frame.encounter=e.kind
			frame.securedBy=e.side
			frame.seconds=e.duration
			frame.hp=e.hp
			frame.casts=e.casts
		frames.append(frame)
		previous=f
	return {"format":1,"teams":[league.team().tag,league.data.teams[int(p.opponent)].tag],
		"winner":int(r.winner),"frames":frames}.duplicate(true)

static func encode(league) -> String:
	var data := from_pending(league)
	return "" if data.is_empty() else JSON.stringify(data)

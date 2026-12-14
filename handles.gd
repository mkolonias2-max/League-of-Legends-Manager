extends RefCounted

# Handles are keyed by player ID. Never advance the simulation RNG during migration.
const FIRST="Ae|Ak|Al|An|Arc|Ari|Ast|Ash|Az|Bai|Bex|Bri|Cael|Cal|Cer|Ciel|Cy|Da|Dex|Dra|Ech|El|Eon|Eri|Fa|Fen|Fi|Fla|Fro|Ga|Gin|Ha|Hae|Haru|Hei|Hy|Iri|Jae|Jin|Juno|Kai|Ke|Ken|Ki|Kira|Ko|Ku|Ky|Lei|Lin|Lio|Lu|Lumi|Lyn|Ma|Mav|Mei|Mi|Min|Mo|Nai|Ne|Ni|No|Ny|Oni|Ori|Pha|Py|Qin|Rai|Rei|Ren|Ri|Ro|Ru|Ry|Sai|Sei|Shin|Sol|Su|Syl|Tae|Te|Ten|To|Tor|Umi|Val|Ve|Vi|Vox|Wei|Win|Xi|Yan|Ye|Yo|Yu|Zai|Zen|Ze|Zi"
const LAST="a|ace|ai|al|an|ao|ar|as|ax|ay|bo|chi|co|da|dan|den|dex|do|dra|el|en|eo|er|es|ex|fin|ga|go|ha|han|ho|i|ia|ian|iel|in|io|ion|is|ix|ja|jin|ka|kai|ki|ko|ku|la|lan|leo|li|lin|lo|lune|ma|mi|min|mir|mo|na|neo|ni|no|nova|nyx|on|or|os|ox|ra|ran|re|ren|ri|rin|ro|ron|ru|ry|sa|sha|shi|sin|sky|so|son|ster|su|ta|tan|to|ton|tsu|u|us|va|ven|vi|vin|vo|vy|wan|wen|woo|x|ya|yeon|yn|yo|yu|za|zen|zo"
const WORDS="Afterglow|Apex|Arrowhead|Atlas|Blackout|Blaze|Blitz|Blossom|BlueJay|Boreal|Breeze|Chrome|Cinder|Cirrus|Clutch|Comet|Crux|Daybreak|Delphi|Drift|Dusk|Echo|Ember|Enigma|Falcon|Flare|Flicker|Floe|Focus|Ghostlight|Glitch|Haze|Hollow|Horizon|Hush|Icarus|Indigo|Iris|Ivory|Jetstream|Karma|Kite|Koi|Lark|Lotus|Lyric|Mango|Marble|Mirage|Mist|Mochi|Moonlit|Nebula|Neon|Nightfall|Nimbus|North|Nova|Obsidian|Onyx|Orbit|Orion|Overtime|Panda|Paradox|Pebble|Pixel|Prism|Pulse|Quasar|Rainfall|Rebel|Reverb|Rook|Rune|Saffron|Sage|Silk|Silver|Slate|Snare|Solstice|Sora|Spark|Sprout|Stellar|Sway|Tempest|Thorn|Tidal|Tiger|Torque|Trace|Umbra|Vale|Velvet|Vertex|Vesper|Violet|Whisper|Willow|Wisp|Wolf|Zenith|Zero"
static var prefixes=FIRST.split("|")
static var endings=LAST.split("|")
static var words=WORDS.split("|")

static func placeholder(value:String)->bool:
	var s:=value.to_lower().strip_edges()
	for prefix in ["academy","trialist"]:
		if s.begins_with(prefix):
			var tail:=s.trim_prefix(prefix).strip_edges().trim_prefix("#").strip_edges()
			if tail.is_valid_int(): return true
	return false

static func taken(players:Array,exclude:int=-1)->Dictionary:
	var used:Dictionary={}
	for p in players:
		if int(p.id)!=exclude: used[str(p.name).strip_edges().to_lower()]=true
	return used

static func generate(id:int,used:Dictionary,salt:int=0)->String:
	var generator:=RandomNumberGenerator.new()
	generator.seed=132931*id+salt*271+93551
	for attempt in range(512):
		var handle:String
		if attempt<3 and generator.randf()<.30:
			handle=words[generator.randi()%words.size()]
		else:
			var first:String=prefixes[generator.randi()%prefixes.size()]
			var end:String=endings[generator.randi()%endings.size()]
			if first.right(1).to_lower()==end.left(1): continue
			handle=first+end
		if handle.length()>=4 and not used.has(handle.to_lower()): return handle
	var extra:="Aero"
	while used.has(extra.to_lower()): extra+="x"
	return extra

# Names in box scores are snapshots. Keep the IDs, picks, RNG, contracts and totals intact.
static func sync_names(career:Dictionary,renamed:Dictionary):
	if renamed.is_empty(): return
	var old_names:Dictionary={}
	for id in renamed:
		old_names[renamed[id]]=str(career.players[int(id)].name)
	var snapshots:Array=career.history.duplicate()
	if not career.pending.is_empty():
		snapshots.append(career.pending.result)
		snapshots.append_array(career.pending.result.timeline)
	for r in snapshots:
		for side in r.get("players",[]):
			for p in side:
				var pid:=int(p.get("id",-1))
				if renamed.has(pid): p.name=career.players[pid].name
		if r.has("event") and str(r.event).contains(" eliminates "):
			for old in old_names:
				var event:=str(r.event)
				var opening:=event.get_slice(" eliminates ",0)
				var target:=event.get_slice(" eliminates ",1)
				if opening==old or opening.ends_with(" "+old):
					opening=opening.trim_suffix(old)+old_names[old]
				if target==old: target=old_names[old]
				r.event=opening+" eliminates "+target
	for i in range(career.last_training.size()):
		var report:=str(career.last_training[i])
		var old:=report.get_slice(" improved ",0)
		if old_names.has(old): career.last_training[i]=old_names[old]+report.trim_prefix(old)

static func migrate(career:Dictionary)->int:
	var used:=taken(career.players)
	var renamed:Dictionary={}
	for p in career.players:
		if not placeholder(str(p.name)): continue
		var id:=int(p.id)
		renamed[id]=str(p.name)
		p.name=generate(id,used,int(career.club)+1)
		used[p.name.to_lower()]=true
	sync_names(career,renamed)
	return renamed.size()

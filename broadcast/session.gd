extends RefCounted

# A replay can only finish the exact pending game that started it.
const Packet = preload("res://broadcast/match_packet.gd")
const NATIVE := "LeagueBroadcast"
var host
var token := ""
var slot := 0
var signature := ""
var wait := 0.0

func active() -> bool:
	return not token.is_empty()

func begin(league, android_host=null) -> bool:
	if active() or league.data.pending.is_empty() or league.save_failed: return false
	if android_host == null:
		if not Engine.has_singleton(NATIVE): return false
		android_host = Engine.get_singleton(NATIVE)
	var packet := Packet.encode(league)
	if packet.is_empty(): return false
	slot = league.active_slot
	signature = packet.sha256_text()
	token = Crypto.new().generate_random_bytes(16).hex_encode()
	if token.length()!=32 or not android_host.launch(token, packet):
		token=""
		return false
	host = android_host
	wait = 0.0
	return true

func poll(league, delta:float) -> String:
	if not active(): return "inactive"
	wait += delta
	if wait < .1: return "waiting"
	wait = 0
	var status: String = host.status(token)
	if status == "waiting": return status
	var expected := token
	token = ""
	host = null
	if slot != league.active_slot or league.data.pending.is_empty(): return "stale"
	if Packet.encode(league).sha256_text() != signature: return "stale"
	if status == "done:" + expected:
		league.finish_pending()
		return "finished"
	if status == "fallback": return "fallback"
	return "cancelled"

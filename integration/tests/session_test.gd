extends SceneTree
const Session=preload("res://broadcast/session.gd")
class FakeActivity:
	var ticket:=""
	var response:="waiting"
	var packet:=""
	var ready:=true

	func launch(token:String,json:String)->bool:
		ticket=token
		packet=json
		return ready

	func status(token:String)->String:
		if token!=ticket: return "fallback"
		return response

var errors:=0
var checks:=0
func expect(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL: "+what)

func _initialize():
	call_deferred("run")

func run():
	var state=root.get_node("League")
	if not state.Careers.available(1) or not state.Careers.available(2):
		printerr("Run only with empty test slots.")
		quit(1)
		return
	var session=Session.new()
	var host=FakeActivity.new()
	state.rng.seed=1234
	state.fresh(2)
	expect(not session.begin(state,host),"No empty fixtures")
	state.prepare_match()
	var game:Dictionary=state.data.pending.duplicate(true)
	var history:int=state.data.history.size()
	expect(not session.begin(state),"Standard build keeps native viewer")
	host.ready=false
	expect(not session.begin(state,host) and not session.active(),"Missing viewer")
	host.ready=true
	state.save_failed=true
	expect(not session.begin(state,host),"Unsaved match is blocked")
	state.save_failed=false
	expect(session.begin(state,host) and host.ticket.length()==32,"Valid session")
	expect(not session.begin(state,host),"Block double launch")
	expect(session.poll(state,.11)=="waiting","Do not settle while viewing")
	var initial:String=host.ticket
	var json:String=host.packet
	host.response="cancelled"
	expect(session.poll(state,1)=="cancelled" and state.data.pending==game,"Back keeps pending match")
	expect(state.load_game(1) and session.begin(state,host),"Resume after process loss")
	expect(JSON.parse_string(host.packet)==JSON.parse_string(json) and host.ticket!=initial,"Same outcome and fresh session")
	host.response="done:"+initial
	expect(session.poll(state,1)=="cancelled" and state.data.history.size()==history,"Old reply cannot settle")
	expect(session.begin(state,host),"Relaunch")
	host.response="fallback"
	expect(session.poll(state,1)=="fallback" and not state.data.pending.is_empty(),"Fallback keeps outcome")
	expect(session.begin(state,host) and state.save_as(2),"Save copy")
	host.response="done:"+host.ticket
	expect(session.poll(state,1)=="stale" and state.data.history.size()==history,"No cross-slot settlement")
	state.load_game(1)
	expect(session.begin(state,host),"Start changed fixture test")
	state.data.pending.result.timeline[0].event="different game"
	host.response="done:"+host.ticket
	expect(session.poll(state,1)=="stale" and state.data.history.size()==history,"A different pending result is protected")
	state.load_game(1)
	expect(session.begin(state,host),"Final start")
	host.response="done:"+host.ticket
	expect(session.poll(state,1)=="finished" and state.data.pending.is_empty() and state.data.week==1,"Exactly one week")
	var after:int=state.data.history.size()
	expect(after>history and session.poll(state,1)=="inactive" and state.data.history.size()==after,"Duplicate completion")
	expect(state.load_game(2) and state.data.week==0 and not state.data.pending.is_empty(),"Unrelated save preserved")
	print(checks," session checks, ",errors," failures")
	quit(1 if errors else 0)

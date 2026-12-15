extends Node
# Used only by the Android emulator job. The production asset export never includes this scene.
var session=preload("res://broadcast/session.gd").new()
var step=0
var original:String
const expected=["cancelled","fallback","cancelled","finished"]

func fail(reason:String):
	set_process(false)
	print("LEAGUE_CHECK_FAILED ",reason)

func _ready():
	if not Engine.has_singleton("LeagueBroadcast"):
		fail("plugin")
		return
	League.rng.seed=12162
	if not League.fresh(2) or not League.prepare_match():
		fail("prepare")
		return
	original=JSON.stringify(League.data.pending)
	call_deferred("start")

func start():
	if not session.begin(League): fail("start "+str(step))

func _process(delta:float):
	if not session.active(): return
	var status:String=session.poll(League,delta)
	if status=="waiting": return
	if status!=expected[step]:
		fail("return "+str(step)+" "+status)
		return
	print("LEAGUE_CHECK_STEP ",step," ",status)
	step+=1
	if step==expected.size():
		if League.data.week!=1 or not League.data.pending.is_empty() or not League.load_game(1) or League.data.week!=1:
			fail("persistence")
			return
		print("LEAGUE_HOST_VERIFIED")
		set_process(false)
		return
	if original!=JSON.stringify(League.data.pending):
		fail("changed")
		return
	get_tree().create_timer(.6).timeout.connect(start)

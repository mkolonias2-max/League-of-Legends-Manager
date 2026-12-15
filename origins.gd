extends RefCounted

const TRAITS=["coordination","learning","focus","discipline","resilience","creativity"]
const EVENTS=[[0,"The garden game","Someone brings a ball and a set of wooden targets into the garden. What do you do?",["Try to hit the smallest target.",[0,4],"coordination"],["Invent a game with your own rules.",[8,9],"creativity"],["Play with everyone rather than keeping score.",[7,10],"resilience"]],[0,"A rainy afternoon","You have an entire rainy afternoon to yourself.",["Build a complicated puzzle.",[2,8],"focus"],["Practise throwing a ball at a mark.",[0,4],"coordination"],["Read a story until bedtime.",[9,10],"discipline"]],[0,"Your first defeat","A friend beats you at a game you thought you were good at.",["Ask how they did it.",[3,8],"learning"],["Try again until you win.",[1,9],"discipline"],["Congratulate them and play something else.",[7,10],"resilience"]],[0,"A family outing","You can choose an activity for the afternoon.",["Visit a sports hall.",[0,6],"coordination"],["Play board games at home.",[7,8],"focus"],["Explore the neighbourhood.",[3,5],"creativity"]],[0,"A difficult school task","You are struggling to finish a classroom assignment.",["Break it into small steps.",[2,9],"discipline"],["Ask the teacher for help.",[3,8],"learning"],["Try a different approach.",[5,7],"creativity"]],[0,"A small table","A relative has an old miniature pool table.",["Practise straight shots.",[0,4],"coordination"],["Make up cushion challenges.",[3,5],"creativity"],["Watch how an older cousin plays.",[1,8],"learning"]],[0,"The school race","A school sports day is coming up.",["Practise every afternoon.",[4,6],"discipline"],["Join a friend for training.",[3,9],"resilience"],["Focus on staying calm at the start.",[7,10],"focus"]],[0,"The missing piece","Your favourite puzzle is missing one piece.",["Find a way to finish it anyway.",[3,5],"creativity"],["Search carefully for the piece.",[2,9],"focus"],["Start a different puzzle.",[7,8],"resilience"]],[0,"Birthday money","You have a little birthday money to spend.",["Buy a simple ball game.",[0,4],"coordination"],["Save it for something bigger.",[8,9],"discipline"],["Buy a puzzle to share.",[2,7],"learning"]],[0,"The steady hand","Your class is making a model from small pieces.",["Make the most precise model you can.",[2,4],"coordination"],["Try an unusual design.",[3,5],"creativity"],["Help a classmate finish theirs.",[7,9],"resilience"]],[0,"A new club","A teacher suggests joining an after-school club.",["Choose a sports club.",[0,6],"coordination"],["Choose chess or strategy games.",[7,8],"focus"],["Try a new activity every week.",[3,5],"learning"]],[0,"Practice makes progress","You can almost complete a new skill, but not quite.",["Repeat the hard part slowly.",[2,4],"discipline"],["Experiment with different movements.",[3,5],"creativity"],["Ask someone to demonstrate it.",[1,8],"learning"]],[1,"The snooker hall","An older relative takes you to a local snooker hall.",["Ask to try a few straight pots.",[0,4,2],"coordination"],["Watch the players construct breaks.",[1,8,10],"learning"],["Try to leave the cue ball safe.",[7,3,9],"focus"]],[1,"A borrowed cue","A neighbour lends you a cue for the weekend.",["Practise long reds.",[0,4],"discipline"],["Practise screw and follow.",[2,5],"coordination"],["Play a friend for fun.",[7,9],"resilience"]],[1,"School or practice","You have homework and a chance to practise.",["Finish homework then practise.",[2,9],"discipline"],["Ask for a shorter practice session.",[1,8],"focus"],["Spend the afternoon on difficult shots.",[0,5],"coordination"]],[1,"The patient opponent","A friend rarely takes a risky shot.",["Learn their safety approach.",[7,8],"learning"],["Try to open the game up.",[0,1],"creativity"],["Practise escaping their snookers.",[3,7],"resilience"]],[1,"The long reach","The cue ball is awkwardly far away.",["Practise using a rest.",[6,4],"discipline"],["Learn to bridge comfortably.",[6,2],"coordination"],["Plan positions that avoid the problem.",[3,8],"focus"]],[1,"A televised final","You catch a professional match on television.",["Study the break building.",[1,2],"learning"],["Study the safety exchanges.",[7,8],"focus"],["Watch how players handle pressure.",[9,10],"resilience"]],[1,"The colour drill","A club member shows you a drill with the colours.",["Repeat the sequence accurately.",[2,10],"discipline"],["Experiment with different routes.",[3,5],"creativity"],["Race a friend to finish the drill.",[1,9],"coordination"]],[1,"The awkward bounce","The cue ball keeps bouncing farther than expected.",["Adjust pace a little at a time.",[2,9],"focus"],["Try different spins.",[5,3],"creativity"],["Ask the club coach for advice.",[4,8],"learning"]],[1,"A weekend tournament","The local club has a friendly tournament.",["Enter and try to win.",[0,1],"resilience"],["Play conservatively and learn.",[7,8],"learning"],["Volunteer to help and watch.",[9,10],"focus"]],[1,"A club membership","Your family can manage a modest club membership.",["Choose regular solo practice.",[2,4],"discipline"],["Choose competitive club nights.",[1,7],"resilience"],["Choose occasional lessons.",[3,5],"learning"]],[1,"The chalk mark","A coach marks a spot where the white should finish.",["Practise stopping exactly there.",[2,4],"coordination"],["Try reaching it off a cushion.",[3,5],"creativity"],["Plan the following shot first.",[1,8],"focus"]],[1,"A close game","You lose a frame on the final black.",["Practise black-ball pressure shots.",[0,10],"resilience"],["Review the earlier positional errors.",[2,8],"learning"],["Work on endgame safety.",[7,10],"discipline"]],[2,"Junior championship","You are trailing in a junior event.",["Take on a difficult opening pot.",[0,1],"resilience"],["Wait for an opening with good safety.",[7,8],"focus"],["Reset and focus on one ball at a time.",[2,9],"discipline"]],[2,"The club coach","A coach offers to work on one weakness.",["Rebuild your cue action.",[4,0],"learning"],["Improve positional recovery.",[3,2],"learning"],["Study tactical choices.",[7,8],"focus"]],[2,"The exam week","An important exam and a club tournament fall in the same week.",["Make a balanced schedule.",[9,2],"discipline"],["Prioritise the exam and rest.",[8,10],"resilience"],["Keep a focused practice routine.",[1,4],"focus"]],[2,"A first century attempt","You have a promising break but the next red is difficult.",["Attack the red.",[0,1],"coordination"],["Play for an easier colour route.",[2,3],"focus"],["End the visit with a good safety.",[7,8],"discipline"]],[2,"A new practice partner","A strong junior wants to practise with you.",["Play long tactical frames.",[7,3],"resilience"],["Set break-building challenges.",[1,2],"discipline"],["Exchange advice on technique.",[4,5],"learning"]],[2,"A difficult table","The cloth is unfamiliar and the cushions play differently.",["Spend time judging pace.",[2,9],"focus"],["Practise cushion escapes.",[3,7],"creativity"],["Adjust spin and cue delivery.",[4,5],"coordination"]],[2,"A decision about school","You are thinking about your next years of education.",["Keep snooker and school balanced.",[8,9],"discipline"],["Join a structured sports programme.",[1,4],"learning"],["Keep playing locally with friends.",[7,10],"resilience"]],[2,"The quiet final","A small crowd watches your most important match so far.",["Create a steady pre-shot routine.",[4,9],"discipline"],["Treat it like a normal practice frame.",[2,10],"resilience"],["Study the opponent before playing.",[7,8],"focus"]],[2,"The difficult red pack","Your coach asks you to open the reds during a break.",["Practise routes from the black.",[1,5],"creativity"],["Practise insurance position.",[2,3],"focus"],["Work on consistent cue delivery.",[4,0],"discipline"]],[2,"A long journey","A junior event is being held far from home.",["Plan your rest and practice.",[9,10],"discipline"],["Use the trip to meet players.",[7,8],"learning"],["Enter and embrace the unfamiliar table.",[3,6],"resilience"]],[2,"A losing streak","Several junior matches have gone against you.",["Review your shot choices.",[8,3],"learning"],["Practise fundamentals.",[4,2],"discipline"],["Take a short break and return fresh.",[9,10],"resilience"]],[2,"A tournament invitation","You are invited to play against stronger amateurs.",["Accept and attack when appropriate.",[0,1],"resilience"],["Study their tactical game.",[7,8],"learning"],["Practise colours and close finishes.",[10,2],"focus"]],[3,"Work and practice","Your job leaves only a few hours of practice each week.",["Build a strict routine.",[4,9],"discipline"],["Use short, focused drills.",[2,1],"focus"],["Play competitive club frames.",[7,10],"resilience"]],[3,"Back to the club","After a period away from snooker, you return to your local club.",["Start again with the basics.",[4,0],"discipline"],["Play a stronger opponent.",[7,8],"learning"],["Relearn pace and positional routes.",[2,3],"coordination"]],[3,"The amateur circuit","An amateur competition offers a chance to test yourself.",["Play for high breaks.",[1,0],"coordination"],["Adopt a patient match plan.",[7,8],"focus"],["Focus on closing out frames.",[10,9],"resilience"]],[3,"A change of routine","You have more free time than you used to.",["Take regular coaching.",[4,5],"learning"],["Develop an independent training plan.",[2,9],"discipline"],["Spend time playing different opponents.",[3,7],"creativity"]],[3,"A new ambition","You wonder if a professional tour card is within reach.",["Work on long-potting drills.",[0,4],"discipline"],["Study how professionals build breaks.",[1,2],"learning"],["Improve your tactical and endgame game.",[7,10],"focus"]],[3,"An experienced opponent","A veteran teaches you that experience can beat raw talent.",["Practise tactical exchanges.",[7,8],"learning"],["Learn to recover from poor positions.",[3,6],"resilience"],["Develop a reliable rhythm.",[4,9],"discipline"]]]

static func new_story(n:String,entry_age:int,seed_value:int)->Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var traits:Dictionary={}
	for k in TRAITS: traits[k]=rng.randi_range(38,72)
	var skills:Array=[]
	for i in range(11): skills.append(clampi(rng.randi_range(32,49)+int((int(traits.coordination)-55)/5),25,55))
	var ages:Array=[]
	for age in range(5,mini(entry_age,17)):
		for i in range(3): ages.append(age)
	if entry_age>17:
		ages.append(17)
		ages.append(17+int((entry_age-17)/2))
		ages.append(entry_age-1)
	var d={"name":n,"entry_age":entry_age,"ages":ages,"step":0,"skills":skills,"traits":traits,"history":[],"used":[],"event":-1,"mini":{},"rng_state":str(rng.state),"background":rng.randi_range(0,2)}
	prepare(d)
	return d

static func random_for(d:Dictionary)->RandomNumberGenerator:
	var rng=RandomNumberGenerator.new()
	rng.state=int(str(d.rng_state))
	return rng

static func prepare(d:Dictionary):
	if int(d.step)>=d.ages.size() or int(d.event)>=0 or not d.mini.is_empty(): return
	var age=int(d.ages[int(d.step)])
	var stage=0 if age<=8 else (1 if age<=12 else (2 if age<=16 else 3))
	var pool:Array=[]
	for i in range(EVENTS.size()):
		if int(EVENTS[i][0])==stage and not d.used.map(func(v): return int(v)).has(i): pool.append(i)
	if pool.is_empty():
		for i in range(EVENTS.size()):
			if int(EVENTS[i][0])==stage: pool.append(i)
	var rng=random_for(d)
	d.event=pool[rng.randi_range(0,pool.size()-1)]
	d.rng_state=str(rng.state)

static func event_for(d:Dictionary)->Array:
	if int(d.event)<0: return []
	return EVENTS[int(d.event)]

static func age_now(d:Dictionary)->int:
	return int(d.ages[mini(int(d.step),d.ages.size()-1)])

static func ready_to_finish(d:Dictionary)->bool:
	return int(d.step)>=d.ages.size() and d.mini.is_empty()

static func choose(d:Dictionary,index:int)->bool:
	if index<0 or index>2 or not d.mini.is_empty() or ready_to_finish(d) or int(d.event)<0: return false
	var event=event_for(d)
	var choice:Array=event[3+index]
	var rng=random_for(d)
	var trait_key:String=choice[2]
	var chance=clampf(0.65+float(int(d.traits[trait_key])-55)*0.004+float(int(d.background)-1)*0.045,0.35,0.85)
	var success=rng.randf()<chance
	var exceptional=success and rng.randf()<0.18
	var gain=5 if exceptional else (3 if success else 1)
	for skill in choice[1]:
		var k=int(skill)
		d.skills[k]=mini(100,int(d.skills[k])+gain)
	d.traits[trait_key]=mini(100,int(d.traits[trait_key])+(3 if success else 1))
	var result="A breakthrough!" if exceptional else ("You make good progress." if success else "It is harder than expected, but you learn from it.")
	d.history.append({"age":age_now(d),"title":event[1],"choice":choice[0],"result":result,"gain":gain})
	d.used.append(int(d.event))
	d.event=-1
	d.step=int(d.step)+1
	if int(d.step)%5==0:
		var kind=["timing","memory","reaction"][int(int(d.step)/5-1)%3]
		d.mini={"kind":kind,"target":rng.randf_range(0.25,0.75),"wait":rng.randf_range(1.3,3.0),"sequence":[],"guesses":[]}
		if kind=="memory":
			for i in range(4): d.mini.sequence.append(rng.randi_range(1,4))
	d.rng_state=str(rng.state)
	prepare(d)
	return true

static func memory_press(d:Dictionary,value:int)->bool:
	if d.mini.is_empty() or d.mini.kind!="memory" or value<1 or value>4: return false
	var guesses:Array=d.mini.guesses
	var seq:Array=d.mini.sequence
	if guesses.size()>=seq.size(): return false
	guesses.append(value)
	if guesses.size()==seq.size():
		var correct=0
		for i in range(seq.size()):
			if int(guesses[i])==int(seq[i]): correct+=1
		finish_mini(d,roundi(100.0*correct/seq.size()))
	return true

static func finish_mini(d:Dictionary,score:int)->bool:
	if d.mini.is_empty(): return false
	var kind:String=d.mini.kind
	score=clampi(score,0,100)
	var gain=0 if score<25 else (1 if score<60 else (2 if score<85 else 3))
	var skills=[2,4] if kind=="timing" else ([8,9] if kind=="memory" else [0,3])
	for k in skills: d.skills[k]=mini(100,int(d.skills[k])+gain)
	var trait_key="focus" if kind=="memory" else "coordination"
	d.traits[trait_key]=mini(100,int(d.traits[trait_key])+gain)
	d.history.append({"age":int(d.ages[maxi(0,int(d.step)-1)]),"title":kind.capitalize()+" challenge","choice":"Mini-game","result":"Score: %d / 100"%score,"gain":gain})
	d.mini={}
	prepare(d)
	return true

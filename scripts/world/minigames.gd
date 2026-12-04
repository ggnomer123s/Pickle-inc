extends RefCounted

const TITLES := {
	"brine":["Точный рассол","Perfect brine"],"catch":["Лови пряности","Ingredient catcher"],
	"sort":["Сортировка","Pickle sort"],"heat":["Температура","Fermentation control"],
	"pack":["Укладка банки","Jar master"],"bubble":["Пузырьки","Bubble pop"],
	"memory":["Семенная память","Seed memory"],"water":["Сухие грядки","Watering round"],
	"harvest":["Успей собрать","Harvest dash"],"path":["Садовая тропа","Garden path"],
	"bargain":["Ярмарочный торг","Market bargain"],"lab":["Формула","Lab formula"]
}
const COOK := ["brine","catch","sort","heat","pack","bubble"]

var kind: String
var difficulty: int
var rng := RandomNumberGenerator.new()
var round := 0
var points := 0
var goal := 0
var max_rounds := 0
var board: Array[int] = []
var selected: Array[int] = []
var target := 0
var meter := 50
var started := 0
var finished := false

func _init(id: String,seed_value: int,hard: bool) -> void:
	kind=id
	difficulty=int(hard)
	rng.seed=seed_value
	started=Time.get_ticks_msec()
	if kind=="pack": meter=0
	match kind:
		"brine": max_rounds=3
		"heat": max_rounds=6
		"pack": max_rounds=4
		"memory": max_rounds=6
		"lab": max_rounds=3
		_: max_rounds=5+difficulty
	goal=maxi(1,max_rounds-2+difficulty)
	for index: int in range(6): board.append(rng.randi_range(0,4))
	target=rng.randi_range(0,4)
	if kind=="bubble" and not board.has(target): board[2]=target
	if kind in ["path","water"]: board=[1,2,3,4,5,6]

func phase() -> int:
	return int((sin((Time.get_ticks_msec()-started)/float(280-difficulty*65))+1)*50)

func catch_index() -> int:
	return int((Time.get_ticks_msec()-started)/maxi(320,680-difficulty*170))%6

func act(choice: int) -> void:
	if finished or choice<0 or choice>=6: return
	var good := false
	match kind:
		"brine": good=absi(phase()-50)<=17-difficulty*4
		"catch": good=choice==catch_index() and board[choice]!=0
		"sort": good=choice==target%3
		"heat":
			meter=clampi(meter+(choice-1)*17+rng.randi_range(-11,11),0,100)
			good=meter in range(29+difficulty*4,74-difficulty*4)
		"pack":
			var volume := [3,5,8,9,11,12][choice] as int
			good=volume<=12-meter
			if good: meter+=volume
			if round%2==1: meter=0
		"bubble": good=board[choice]==target or (target==0 and board[choice]<2)
		"memory": good=choice==board[round]
		"water":
			var dry := board.find(board.max())
			good=choice==dry
			board[choice]=0
		"harvest": good=choice==catch_index()
		"path":
			good=choice==target
			if good: target=(target+1)%6
		"bargain":
			var ask := (choice+1)*10
			good=ask<=35+target*6 and ask>=20+target*4
		"lab": good=choice==(target+board[0]+board[1])%6
	if good: points+=1
	round+=1
	finished=round>=max_rounds
	if kind=="pack" and round==1: meter=0
	if kind in ["catch","bubble"]:
		for index: int in range(board.size()): board[index]=rng.randi_range(0,4)
		if kind=="bubble" and not board.has(target): board[2]=target
	if kind in ["sort","lab","bargain"]: target=rng.randi_range(0,4)
	if kind=="bubble" and not board.has(target): board[2]=target

static func reward(game: RefCounted,session: RefCounted,batch_id: int) -> bool:
	if not session.finished or session.points<session.goal: return false
	var id: String=session.kind
	var record: Dictionary=game.state.minigames.get(id,{"best":0,"available":0})
	if session.get_meta("paid",false): return false
	session.set_meta("paid",true)
	record.best=maxi(int(record.best),int(session.points))
	game.state.minigames[id]=record
	if batch_id>0 and id in COOK:
		for batch: Dictionary in game.state.batches:
			if int(batch.get("batch_id",0))==batch_id and not batch.get("mini_reward",false) and int(batch.end)>game.now:
				batch.mini_reward=true
				batch.end=game.now+maxi(1,roundi((float(batch.end)-game.now)*0.85))
				batch.quality=mini(100,int(batch.quality)+3)
				game.state.xp=int(game.state.xp)+7
				return true
		return false
	if game.now<int(record.available): return false
	record.available=game.now+900
	game.state.xp=int(game.state.xp)+10+int(session.difficulty)*5
	game.state.coins=int(game.state.coins)+5+int(session.difficulty)*3
	game.World.detect(game,"minigames",id)
	return true

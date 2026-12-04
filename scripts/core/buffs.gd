extends RefCounted

const BOOST_RATE := 1.5

static func deadline(state: Dictionary, id: String) -> int:
	var boosts: Dictionary = state.get("buffs",{})
	var effect: Dictionary = boosts.get(id,{})
	return int(effect.get("end",0))

static func active(state: Dictionary, id: String, now: int) -> bool:
	return deadline(state,id) > now

static func duration_end(now: int, work: float, until: int) -> int:
	var boosted_work := minf(work,maxf(0.0,until-now)*BOOST_RATE)
	var seconds := work-boosted_work+boosted_work/BOOST_RATE
	return now + maxi(1,ceili(seconds))

static func remaining(now: int, end: int, until: int) -> float:
	var time_left := maxi(0,end-now)
	return time_left + minf(time_left,maxi(0,until-now))*(BOOST_RATE-1.0)

static func activate(state: Dictionary, catalog: RefCounted, id: String, source: String, now: int) -> bool:
	var spec: Dictionary = catalog.row("buffs",id)
	if spec.is_empty():
		return false
	var old_end := deadline(state,id)
	var length := int(spec.seconds)
	var end := mini(maxi(now,old_end)+length,now+length*2)
	if end <= old_end:
		return false
	state.buffs[id] = {"end":end,"source":source}
	var jobs: Array = []
	match id:
		"growth": jobs = state.beds + state.get("tomato_beds",[])
		"brine": jobs = state.batches
	for job: Dictionary in jobs:
		if not job.is_empty() and int(job.end) > now:
			job.end = duration_end(now,remaining(now,int(job.end),old_end),end)
	return true

static func expire(state: Dictionary, now: int) -> bool:
	var expired := false
	for id: String in state.buffs.keys():
		if not active(state,id,now):
			state.buffs.erase(id)
			expired = true
	return expired

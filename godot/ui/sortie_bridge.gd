class_name SortieBridge
## The one door from the expedition screen into a sortie, and from the
## briefing into the finale.
##
## SortieScreen.start(gs, party_ids, dest_id, mags, opts) is React's
## playMission: it spends the slots, rations and magazines
## (Command.launch_sortie) and returns the screen, which emits
## finished(result) with what finalizeMission produced (outcome, reward,
## report, record, quests, discovered, compact, recruit...) after doing
## its bookkeeping and saving. FinaleScreen.start(gs) plays the vaccine
## acts the same way (result = finishVaccineCampaign + report).

## Kept for the tests that set it (the sortie now always has a screen).
static var defer: bool = true


## Starts the sortie. on_screen(Control) is called with the sortie
## screen to show, on_done(result) when it is over. Returns false when
## the sortie can't leave.
static func start(gs: Dictionary, idxs: Array, dest: Dictionary, mags: int, on_screen: Callable, on_done: Callable) -> bool:
	var party_ids := []
	for i: int in idxs:
		if i >= 0 and i < (gs["soldiers"] as Array).size():
			party_ids.append(gs["soldiers"][i]["id"])
	var opts := {assault = bool(dest.get("faction", false)), dest = dest, quests = dest.get("quests", [])}
	var node := SortieScreen.start(gs, party_ids, dest.get("locId", ""), mags, opts)
	if node == null:
		return false
	node.finished.connect(func(result: Variant) -> void: on_done.call(result))
	on_screen.call(node)
	return true


## DEPLOY — MOVE OUT on the briefing: the finale on its screen.
## on_done(result) when the campaign is over.
static func start_finale(gs: Dictionary, on_screen: Callable, on_done: Callable) -> void:
	var node := FinaleScreen.start(gs)
	if node == null:
		on_done.call({tier = "failure", survivors = 0, scenariosCleared = 0, vaccineDelivered = false, retries = 0})
		return
	node.connect("finished", func(result: Variant) -> void: on_done.call(result))
	on_screen.call(node)

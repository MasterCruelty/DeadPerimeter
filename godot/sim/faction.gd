class_name Faction
## The Northgate Compact (port of src/update/faction.js): trade, the
## envoy, and what an assault sortie leaves behind. The data, the day
## tick and the raids are in data/d_faction.gd; setupAssault (the
## garrison inside the mission) belongs to the sortie.

const ICON := {materials = "🔧", food = "🥫", medicine = "💊", ammo = "🔫", sniperAmmo = "🎯", turretAmmo = "🟠"}


static func ensure_compact(gs: Dictionary) -> Dictionary:
	return DFaction.ensure_compact(gs)


static func price_of(gs: Dictionary, item: Dictionary) -> Dictionary:
	var k := DFaction.discount_of(float(ensure_compact(gs)["standing"]))
	var out := {}
	for r: String in item["price"]:
		out[r] = maxi(1, roundi(float(item["price"][r]) * k))
	return out


static func stock_for(gs: Dictionary) -> Array:
	var tier := DFaction.tier_of(float(ensure_compact(gs)["standing"]))
	return DFaction.COMPACT_STOCK.filter(func(i: Dictionary) -> bool: return int(i["tier"]) <= tier)


static func can_afford(gs: Dictionary, price: Dictionary) -> bool:
	var r: Dictionary = gs["resources"]
	for k: String in price:
		if float(r.get(k, 0)) < float(price[k]):
			return false
	return true


## The first purchase of a day sends an envoy: no sortie slot, only the
## rations for the round trip.
static func envoy_needed(gs: Dictionary) -> bool:
	return int(ensure_compact(gs)["envoyDay"]) != int(gs["day"])


static func envoy_food() -> int:
	return DCity.travel_cost(DCity.location(DFaction.COMPACT["locId"]))


static func with_envoy(gs: Dictionary, price: Dictionary) -> Dictionary:
	if not envoy_needed(gs):
		return price
	var p := price.duplicate()
	p["food"] = int(p.get("food", 0)) + envoy_food()
	return p


## Buys stock item `item_id`; returns what was bought (English) or "".
static func buy(gs: Dictionary, item_id: String) -> String:
	var c := ensure_compact(gs)
	var item := {}
	for i: Dictionary in stock_for(gs):
		if i["id"] == item_id:
			item = i
	if item.is_empty() or c["status"] != "neutral":
		return ""
	if item.has("gun") and int(c["guns"]) <= 0:
		return ""
	var price := price_of(gs, item)
	if not can_afford(gs, with_envoy(gs, price)):
		return ""
	var r: Dictionary = gs["resources"]
	if envoy_needed(gs):
		r["food"] = int(r["food"]) - envoy_food()
		c["envoyDay"] = gs["day"]
	var t: Dictionary = c["treasury"]
	for k: String in price:
		r[k] = int(r.get(k, 0)) - int(price[k])
		t[k] = int(t.get(k, 0)) + int(price[k])
	if item.has("gun"):
		c["guns"] = int(c["guns"]) - 1
		Ent.stash_gear(gs, {kind = "gun", w = item["gun"]})
	if item.has("give"):
		for k: String in item["give"]:
			r[k] = mini(99 if k == "sniperAmmo" else 999, int(r.get(k, 0)) + int(item["give"][k]))
	c["standing"] = mini(100, int(c["standing"]) + int(DFaction.STANDING_PER_BUY))
	if item.has("gun"):
		return DWeapons.WPN[item["gun"]]["name"]
	var parts := []
	for k: String in item["give"]:
		parts.append("%d %s" % [int(item["give"][k]), k])
	return ", ".join(parts)


## After the assault sortie: did the Compact fall? null when the sortie
## was not an assault.
static func assault_outcome(gs: Dictionary, m: Dictionary) -> Variant:
	if not m.get("compactAssault", false):
		return null
	var c := ensure_compact(gs)
	var troops := (m.get("humans", []) as Array).filter(func(h: Dictionary) -> bool: return h.get("compact", false))
	var dead := 0
	var colonel := false
	for h: Dictionary in troops:
		var down: bool = h.get("state") == "dead" or float(h.get("hp", 1)) <= 0
		if down:
			dead += 1
			if h.get("colonel", false):
				colonel = true
	if m.get("state") == "won" and (colonel or dead >= ceili(troops.size() * 0.8)):
		c["status"] = "destroyed"
		c["guns"] = 0
		c["treasury"] = {materials = 0, food = 0, medicine = 0, ammo = 0}
		var st: Variant = (DCity.ensure_city(gs)["locs"] as Dictionary).get(DFaction.COMPACT["locId"])
		if st is Dictionary:
			st["infest"] = 0.15
			st["loot"] = 0.1
		return {fallen = true, line = I18n.t("{name} is finished. Their armory is ours.", {name = DFaction.COMPACT["name"]})}
	c["status"] = "hostile"
	c["nextRaidDay"] = int(gs["day"]) + 1
	return {fallen = false, line = I18n.t("{name} survived the attack. Expect them at the wall.", {name = DFaction.COMPACT["name"]})}


## "16🔧 10🥫" (fmt of CompactPanel.jsx).
static func fmt(o: Dictionary) -> String:
	var parts := []
	for k: String in o:
		parts.append("%s%s" % [str(int(o[k])), ICON.get(k, k)])
	return " ".join(parts)

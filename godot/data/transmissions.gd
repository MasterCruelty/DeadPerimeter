class_name Transmissions
## Story-beat transmissions at waves 10 / 20 / 25 (port of
## src/data/transmissions.js).
##
## Each entry has a header (title + sender), timed lines (at = ms from
## the start of the cinematic, speaker, TTS pitch tier, text), the total
## durMs, when the parachute crate drops and lands, and the supplyDrop
## Central Command parachutes onto the perimeter (applied by apply_drop
## when the cinematic ends).

const WAVES := [10, 20, 25]

const DATA := {
	10: {
		title = "INCOMING TRANSMISSION",
		sender = "CENTRAL COMMAND",
		lines = [
			{at = 600.0, speaker = "Command", pitch = "low", text = "Fort Omega, this is Central Command. Do you copy?"},
			{at = 5200.0, speaker = "Command", pitch = "low", text = "We have intel. A vaccine prototype was held at a lab in your sector."},
			{at = 11000.0, speaker = "Command", pitch = "low", text = "Survive. We need that sample."},
			{at = 15500.0, speaker = "Command", pitch = "low", text = "Supply crate inbound. Hold the line. Out."},
		],
		durMs = 21000.0,
		dropAt = 15500.0,
		landAt = 19500.0,
		supplyDrop = {ammo = 100, food = 100, medicine = 25, materials = 30, sniperAmmo = 15},
	},
	20: {
		title = "INCOMING TRANSMISSION",
		sender = "CENTRAL COMMAND",
		lines = [
			{at = 600.0, speaker = "Command", pitch = "low", text = "Omega, Command. Sample location confirmed."},
			{at = 5000.0, speaker = "Command", pitch = "low", text = "Recovery convoy is en route. Estimated arrival in ten waves."},
			{at = 10800.0, speaker = "Command", pitch = "low", text = "Hold the perimeter."},
			{at = 14200.0, speaker = "Command", pitch = "low", text = "Drop coming in hot. Heavy ordnance. Out."},
		],
		durMs = 20000.0,
		dropAt = 14200.0,
		landAt = 18500.0,
		supplyDrop = {ammo = 200, food = 150, medicine = 40, materials = 50, sniperAmmo = 30, turretAmmo = 75},
	},
	25: {
		title = "INCOMING TRANSMISSION",
		sender = "CENTRAL COMMAND",
		lines = [
			{at = 600.0, speaker = "Command", pitch = "low", text = "Omega... this is Command."},
			{at = 4200.0, speaker = "Command", pitch = "low", text = "All other outposts have gone dark."},
			{at = 8800.0, speaker = "Command", pitch = "low", text = "You are the last unit. Hold five more days."},
			{at = 13800.0, speaker = "Command", pitch = "low", text = "The convoy is coming."},
			{at = 17500.0, speaker = "Command", pitch = "low", text = "Every last crate we have. Take it all. Out."},
		],
		durMs = 23500.0,
		dropAt = 17500.0,
		landAt = 22000.0,
		supplyDrop = {ammo = 300, food = 180, medicine = 70, materials = 80, sniperAmmo = 50, turretAmmo = 140},
	},
}

## Resource caps used when the drop lands (finishTransmission).
const CAPS := {ammo = 999, food = 999, medicine = 999, materials = 999, sniperAmmo = 99, turretAmmo = 999}


## What finishTransmission does to the game state once the cinematic
## ends (played out or skipped): marks the wave done so it never
## replays, applies the drop once (capped), records gs.lastSupplyDrop for
## the command screen's banner and clears gs.pendingTransmission. The
## caller saves.
static func apply_drop(gs: Dictionary, wave: int) -> void:
	var done: Array = gs.get("transmissionsDone", [])
	gs["transmissionsDone"] = done
	if not done.has(wave):
		done.append(wave)
		var drop: Dictionary = (DATA.get(wave, {}) as Dictionary).get("supplyDrop", {})
		if not drop.is_empty():
			var res: Dictionary = gs.get("resources", {})
			gs["resources"] = res
			var breakdown := {}
			for k: String in ["ammo", "food", "medicine", "materials", "sniperAmmo", "turretAmmo"]:
				var inc: int = drop.get(k, 0)
				if inc == 0:
					continue
				var before: int = int(res.get(k, 0))
				var after: int = mini(int(CAPS[k]), before + inc)
				res[k] = after
				breakdown[k] = after - before
			gs["lastSupplyDrop"] = {wave = wave, breakdown = breakdown}
	gs["pendingTransmission"] = null

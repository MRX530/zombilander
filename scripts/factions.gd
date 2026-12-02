extends RefCounted
const NAMES = ["Colonos", "Chatarreros", "Errantes"]
var reputation: Array[int] = [0,0,0]
var traded_wave: int = 0
func relation(index: int) -> String:
	var score = reputation[index]
	if score >= 30:
		return "aliados"
	if score <= -25:
		return "hostiles"
	return "neutrales"

func trade(game, index: int) -> bool:
	if index < 0 or index >= NAMES.size() or game.phase != 1 or game.paused or not game.near_bench():
		return false
	if traded_wave == game.wave:
		game.notify("Ya negociaste con una facción hoy.")
		return false
	if reputation[index] <= -25:
		game.notify("Esta facción rechaza el intercambio.")
		return false
	match index:
		0:
			if game.metal < 2:
				game.notify("Colonos: necesitan 2 metal.")
				return false
			game.metal -= 2
			game.wood += 6
		1:
			if game.wood < 4:
				game.notify("Chatarreros: necesitan 4 madera.")
				return false
			game.wood -= 4
			game.metal += 3
		2:
			if game.wood < 2 or game.metal < 1:
				game.notify("Errantes: necesitan 2 madera y 1 metal.")
				return false
			game.wood -= 2
			game.metal -= 1
			game.player_hp = minf(100.0,game.player_hp+35.0)
	reputation[index] = mini(100,reputation[index]+15)
	if index != 2:
		var rival = 1-index
		reputation[rival] = maxi(-100,reputation[rival]-10)
	traded_wave = game.wave
	game.refresh_forecast()
	game.notify("Acuerdo con %s. Reputación +15." % NAMES[index])
	return true

func reward(game) -> void:
	if reputation[0]>=30:
		game.wood += 2
	if reputation[1]>=30:
		game.metal += 1
	if reputation[2]>=30:
		game.player_hp = minf(100.0,game.player_hp+10)

func hostile_count() -> int:
	var count = 0
	for value in reputation:
		if value <= -25:
			count += 1
	return count

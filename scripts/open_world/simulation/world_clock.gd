extends RefCounted
## Fixed logical seconds, with bounded catch-up and retained backlog.
const INTERVAL: float = 1.0
const MAX_TICKS: int = 4
var seconds: int = 0
var debt: float = 0.0
func advance(delta: float) -> int:
	if not is_finite(delta) or delta<=0.0: return 0
	debt += delta
	var count: int = mini(MAX_TICKS,floori(debt/INTERVAL))
	debt -= float(count)*INTERVAL
	seconds += count
	return count

func day() -> int:
	return 1+floori((400.0+float(seconds))/1200.0)

func hour() -> float:
	return fposmod(8.0+float(seconds)*24.0/1200.0,24.0)

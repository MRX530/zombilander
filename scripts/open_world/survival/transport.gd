extends RefCounted
## One player-owned restored utility vehicle. Parked world position persists.
const Inventory = preload("res://scripts/open_world/survival/inventory.gd")
const SIZE = Vector3(2.0,1.85,4.85)
const COLLIDER_Y: float = SIZE.y*0.5
var owned: bool = false
var parked: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var fuel: float = 0.0
var condition: float = 100.0

func restore_vehicle(inventory: Inventory,at: Vector2) -> bool:
	if owned or not inventory.transact({"scrap":10,"wood":2,"cloth":2},{}) : return false
	owned = true
	parked = at
	condition = 100.0
	fuel = 0.0
	return true

func refuel(inventory: Inventory) -> bool:
	if not owned or fuel>80.0 or not inventory.remove("fuel"): return false
	fuel += 20.0
	return true

func repair(inventory: Inventory) -> bool:
	if not owned or condition>=100.0 or not inventory.transact({"scrap":2},{}) : return false
	condition = minf(100.0,condition+35.0)
	return true

func travel(meters: float,collision: bool = false) -> void:
	fuel = maxf(0.0,fuel-maxf(0.0,meters)*0.09)
	condition = maxf(0.0,condition-maxf(0.0,meters)*0.007-(0.20 if collision else 0.0))

func speed_factor() -> float:
	if fuel<=0.0 or condition<=0.0: return 0.0
	return lerpf(1.2,2.6,condition/100.0)

func snapshot() -> Dictionary:
	return {"owned":owned,"parked":parked,"yaw":yaw,"fuel":fuel,"condition":condition}

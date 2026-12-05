extends RefCounted
## Visit each cell at most once, never dereference an out-of-world result.
static func find(world,asset_id:String,campus:bool=false)->Dictionary:
	var bounds:Rect2i=world.profile.bounds
	var limit:int=maxi(maxi(absi(bounds.position.x),absi(bounds.position.y)),maxi(absi(bounds.end.x-1),absi(bounds.end.y-1)))
	for radius in range(limit+1):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius:continue
				var cell:=Vector2i(x,z)
				if not world.permits(cell):continue
				var data:Dictionary=world.generate(cell)
				for lot in data.get("buildings",[]):
					if lot.get("external_asset","")==asset_id and lot.has("campus_id")==campus:return lot
	return {}

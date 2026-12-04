extends SceneTree
const RootPath="res://assets/models/house_model/baked/"
var checks:int=0
var failures:int=0
func _initialize(): call_deferred("run")
func check(ok:bool,msg:String):
	checks+=1
	if not ok: failures+=1;push_error("FAIL: "+msg)
func run():
	var packed:PackedScene=load(RootPath+"casa_modelo_uv.glb")
	var root_node:Node3D=packed.instantiate();root.add_child(root_node)
	var chart_count:int=0
	for item in root_node.find_children("*","MeshInstance3D",true,false):
		for i in range(item.mesh.get_surface_count()):
			var arrays:Array=item.mesh.surface_get_arrays(i)
			var mat:Material=item.mesh.surface_get_material(i)
			if mat==null or not mat.resource_name.substr(0,2) in ["01","02","03","04","05"]:continue
			var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
			check(uv.size()==arrays[Mesh.ARRAY_VERTEX].size(),"UV2 per vertex "+mat.resource_name)
			var valid:bool=true
			for x in uv:
				if x.x<0 or x.x>1 or x.y<0 or x.y>1:valid=false
			check(valid,"bounded atlas UV "+mat.resource_name)
			chart_count+=1
	check(chart_count==5,"all five exterior masonry material groups remapped")
	for name in ["exterior_albedo.jpg","exterior_normal.png","exterior_ao.png"]:
		var tex:Texture2D=load(RootPath+name)
		check(tex!=null and tex.get_width()==2304 and tex.get_height()==2304,"atlas dimensions "+name)
	var image:=Image.load_from_file(RootPath+"exterior_ao.png")
	var min_v:float=1.0;var max_v:float=0.0
	for y in range(0,image.get_height(),12):
		for x in range(0,image.get_width(),12):
			var v:float=image.get_pixel(x,y).r;min_v=minf(min_v,v);max_v=maxf(max_v,v)
	check(max_v-min_v>.12,"AO contains actual spatial variation")
	print("HOUSE_UV ",JSON.stringify({"checks":checks,"failures":failures,"mesh_groups":chart_count,"ao_range":[min_v,max_v]}))
	root_node.free();quit(0 if failures==0 else 1)

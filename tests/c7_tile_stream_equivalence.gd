extends SceneTree
const World=preload("res://scripts/open_world/chunk_world.gd")
const Presenter=preload("res://scripts/open_world/terrain/chunk_presenter.gd")
const Tile=preload("res://scripts/open_world/terrain/house_tile_variant.gd")

func _initialize()->void:
 call_deferred("run")

func fail(message:String)->void:
 push_error("FAIL: "+message)
 quit(1)

# Compare the exact same enabled property on both revisions, not the
# different parcel layout produced by disabling the authored model.
func describe(node:Node,items:Array)->void:
 var entry:Array=[String(node.name) if not String(node.name).begins_with("@") else "",node.get_class()]
 if node is Node3D:
  entry.append(str(node.transform))
  entry.append(node.visible)
 if node is MeshInstance3D and node.mesh!=null:
  var surfaces:Array=[]
  for i in range(node.mesh.get_surface_count()):
   var arrays:Array=node.mesh.surface_get_arrays(i)
   var mat:Material=node.mesh.surface_get_material(i)
   var material_type:String=mat.get_class() if mat!=null else ""
   surfaces.append([var_to_bytes(arrays).hex_encode().sha256_text(),material_type])
  entry.append(surfaces)
  entry.append(int(node.cast_shadow))
 if node is CollisionShape3D and node.shape!=null:
  entry.append(node.disabled)
  entry.append(node.shape.get_class())
  if node.shape is BoxShape3D:entry.append(str(node.shape.size))
  elif node.shape is CylinderShape3D:entry.append([node.shape.height,node.shape.radius])
  elif node.shape is SphereShape3D:entry.append(node.shape.radius)
 items.append(entry)
 for child in node.get_children():describe(child,items)

func run()->void:
 if not Tile.enabled:fail("tile disabled");return
 var w=World.new(194,2,64,World.Profile.TOWN_ID)
 var p=Presenter.new()
 root.add_child(p)
 p.setup(w)
 p.sync_at(Vector2(16,16),25)
 var chunk:Node3D=p.presented.get(Vector2i(-1,0))
 if chunk==null:fail("missing chunk");return
 var home:Node3D
 for child in chunk.get_children():
  if child.get_meta("building_id","")==Tile.SITE:home=child;break
 if home==null:fail("missing house");return
 var model:Node3D=home.get_node_or_null("CasaTejas")
 if model==null:fail("missing model");return
 for key in ["ClayTiles","HipRidgeCaps","SandStucco","EntryCanopy","ServiceCourt","ServiceChair/ChairSolid","ServiceGateReturnSolid","TerraceBenchSolid","TerraceGardenSolid","CornerVine"]:
  if not model.has_node(key):fail("missing "+key);return
 var items:Array=[]
 describe(home,items)
 var solids:Array=chunk.get_meta("town_solids",[])
 var yards:Array=chunk.get_meta("residential_yards",[])
 var records:Array=[]
 for record in yards:records.append([record.site,record.kind,str(record.rect)])
 var bounds:Array=[]
 for rect in solids:bounds.append(str(rect))
 var result:Dictionary={"nodes":items.size(),"node_signature":JSON.stringify(items).sha256_text(),"nav_signature":JSON.stringify(bounds).sha256_text(),"yard_signature":JSON.stringify(records).sha256_text(),"roof_triangles":model.get_meta("roof_triangles",0),"missing_tiles":model.get_meta("missing_tiles",0),"hip_caps":model.get_meta("hip_caps",0)}
 print("C7_TILE_SIGNATURE ",JSON.stringify(result))
 p.free()
 quit(0)

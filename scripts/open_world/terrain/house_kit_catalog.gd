extends RefCounted
## Data only. No world RNG, scene dependencies, persistent recipe state or geometry.
const SITE="building:-1:0:3"
const FAMILIES=["body_front","body_rear","body_left","body_right","body_corner","body_shell","plinth","roof","roof_tank","front_gallery","front_trim","door","windows","wear","misc"]
const FIXED={"body":0,"roof":"slab","front":"gallery","door":"wood","windows":"aluminium_grille","paint":"green","wear":"approved","objects":["approved_court"],"pieces":FAMILIES}
const ROOFS=["gable_zinc","mono_zinc","slab"]
const FRONTS=["grille","plain","gallery"]
const PAINTS=["cream","green","blue_grey","terracotta","cement"]
static func eligible(lot:Dictionary)->bool:
 return lot.get("scale_v3",false) and lot.get("kind","")=="house" and int(lot.get("variant",-1)) in [0,1] and not lot.get("two_storey_authored",false)
static func fixed(seed_value:int,site:String)->bool:
 return seed_value==194 and site==SITE
static func signature(recipe:Dictionary)->String:
 return str(recipe.roof)+":"+str(recipe.front)+":"+str(recipe.paint)
static func neighbors(a:Dictionary,b:Dictionary)->bool:
 return a.id!=b.id and (a.position as Vector2).distance_to(b.position)<=32.0
static func valid_recipe(recipe:Dictionary,lot:Dictionary,allow_gallery:bool)->bool:
 return int(recipe.get("body",-1))==int(lot.variant) and recipe.get("roof","") in ROOFS and recipe.get("front","") in FRONTS and recipe.get("paint","") in PAINTS and (recipe.front!="gallery" or allow_gallery) and (recipe.get("objects",[]) as Array).size()<=2
static func recipes(seed_value:int,lots:Array,overrides:Dictionary={},gallery_allowed:Dictionary={})->Dictionary:
 # Complete population is sorted by ID, not by sector streaming order.
 var ordered:Array=[]
 for lot in lots:
  if eligible(lot):ordered.append(lot)
 ordered.sort_custom(func(a,b):return str(a.id)<str(b.id))
 var result:Dictionary={}
 # Reserve manually pinned lots before any procedural choices.
 for lot in ordered:
  if fixed(seed_value,lot.id):result[lot.id]=FIXED.duplicate(true)
  elif overrides.has(lot.id) and valid_recipe(overrides[lot.id],lot,gallery_allowed.get(lot.id,false)):
   result[lot.id]=overrides[lot.id].duplicate(true)
 for lot in ordered:
  if not result.has(lot.id):continue
  for other in ordered:
   if other.id==lot.id or not result.has(other.id) or not neighbors(lot,other):continue
   if signature(result[lot.id])==signature(result[other.id]):
    push_error("Conflicting manual house recipes: "+lot.id+" and "+other.id)
    return {}
 for lot in ordered:
  if result.has(lot.id):continue
  var blocked:Dictionary={}
  for other in ordered:
   if result.has(other.id) and neighbors(lot,other):blocked[signature(result[other.id])]=true
  var allowed:Array=FRONTS if gallery_allowed.get(lot.id,false) else FRONTS.slice(0,2)
  var options:Array=[]
  for roof in ROOFS:
   for front in allowed:
    for paint in PAINTS:
     options.append({"body":lot.variant,"roof":roof,"front":front,"paint":paint})
  var offset:int=posmod(hash([seed_value,lot.id,0x4b17]),options.size())
  var chosen:Dictionary={}
  for i in range(options.size()):
   var candidate:Dictionary=options[(i+offset)%options.size()]
   if not blocked.has(signature(candidate)):chosen=candidate.duplicate(true);break
  if chosen.is_empty():push_error("No safe house recipe: "+lot.id);return {}
  chosen["door"]=["wood","metal","reinforced"][posmod(hash([seed_value,lot.id,1]),3)]
  chosen["windows"]=["aluminium_grille","wood","grille"][posmod(hash([seed_value,lot.id,2]),3)]
  chosen["wear"]=["humidity","cracks","vine","humidity" if chosen.roof=="slab" else "zinc_rust"][posmod(hash([seed_value,lot.id,3]),4)]
  chosen["objects"]=[["buckets"],["chairs"],["rubble"],["plants"]][posmod(hash([seed_value,lot.id,4]),4)]
  result[lot.id]=chosen
 return result

## Phase B only: explicit three-lot preview, not a town-wide deployment.
const PREVIEW={
 "building:-2:0:3":{"body":0,"roof":"gable_zinc","front":"plain","door":"wood","windows":"wood","paint":"terracotta","wear":"humidity","objects":[]},
 "building:-2:0:2":{"body":1,"roof":"mono_zinc","front":"gallery","door":"metal","windows":"aluminium_grille","paint":"blue_grey","wear":"zinc_rust","objects":[]},
 "building:-1:0:1":{"body":1,"roof":"slab","front":"grille","door":"reinforced","windows":"grille","paint":"cream","wear":"cracks","objects":[]}
}

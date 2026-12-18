# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

extends RefCounted
## Resolve local emitters embedded in compact hanging fixtures. World-space
## static proxy batches only. Never change a ray mask or shorten a shadow ray.
## prepare() snapshots the lights before loading; scan() runs in mesh decode.
## commit() and sync() run on the scene thread. No proxy/BVH is retained.
const PROBES=256
const MAX_DROP=.46
const FOOTPRINT=125.
var _sources:Array=[]
var _lamps:Dictionary={}
var fits:Dictionary={}
var _dirty=false
var _active=false

func prepare(lamps:Array):
 for lamp in lamps:
  if not lamp is OmniLight3D or lamp.get_meta("area",false):continue
  if lamp.light_size<=.0 or lamp.light_size>.16:continue
  var id:int=lamp.get_instance_id()
  _sources.append([id,lamp.position,lamp.light_size])
  _lamps[id]=weakref(lamp)

# Deterministic lateral/downward directions. Rays start on the receiving
# side and target different points on the finite disk, as in visibility.rgen.
static func _blocked(tree:TriangleMesh,center:Vector3,radius:float,early:bool)->int:
 var count=0
 for i in PROBES:
  var h:float=(i+.5)/PROBES
  var angle:float=i*2.39996323
  var side:=Vector3(-sin(angle),0.,cos(angle))
  var outward:=Vector3(side.z,0.,-side.x)*sqrt(1.-h*h)+Vector3.DOWN*h
  var radial:float=radius*sqrt(fposmod((i+.5)*.754877666,1.))
  var phase:float=TAU*fposmod((i+.5)*.56984029,1.)
  var end_point:=center+radial*(side*cos(phase)+side.cross(outward)*sin(phase))
  var start:=center+outward*4.5
  var stop:=end_point.move_toward(start,.0015)
  if not tree.intersect_segment(start,stop).is_empty():
   count+=1
   if early:return count
 return count

static func _fit(verts:PackedVector3Array,indices:PackedInt32Array,center:Vector3,radius:float)->Vector2:
 # Require a compact tip centred below the emitter and a surrounding
 # canopy in all octants. Reject sconce backs, floors and broad undersides.
 var nearby:=PackedByteArray()
 nearby.resize(verts.size())
 var sectors:=0
 var low:=.0
 var tip:=.0
 var crown:=0
 for i in verts.size():
  var v:Vector3=verts[i]-center
  if absf(v.y)>.72:continue
  var d:float=v.x*v.x+v.z*v.z
  if d>.74*.74:continue
  nearby[i]=1
  if v.y>.025 and d>.19*.19 and d<.72*.72:
   sectors|=1<<(floori(atan2(v.z,v.x)*4./PI)&7)
   crown+=1
  if v.y<low:
   low=v.y
   tip=d
  elif is_equal_approx(v.y,low):tip=maxf(tip,d)
 var drop:float=-low+radius+.025
 if low>-.75*radius or drop>MAX_DROP or tip>radius*radius:return Vector2.ZERO
 if sectors!=255 or crown<16:return Vector2.ZERO
 var faces:=PackedVector3Array()
 for i in range(0,indices.size(),3):
  var a:int=indices[i]
  var b:int=indices[i+1]
  var c:int=indices[i+2]
  if not (nearby[a] or nearby[b] or nearby[c]):continue
  faces.append(verts[a])
  faces.append(verts[b])
  faces.append(verts[c])
 var tree:=TriangleMesh.new()
 if faces.is_empty() or not tree.create_from_faces(faces):return Vector2.ZERO
 var hits:=_blocked(tree,center,radius,false)
 if hits<PROBES/4:return Vector2.ZERO
 var moved:=center+Vector3.DOWN*drop
 if _blocked(tree,moved,radius,true)>0:return Vector2.ZERO
 # Approximate transmitted flux. Keep a small diffuse contribution from
 # opaque proxies standing in for glass; do not increase source energy.
 var transmission:float=1.-float(hits)/PROBES
 return Vector2(drop,.135+.76*transmission)

func scan(verts:PackedVector3Array,indices:PackedInt32Array)->Array:
 if _sources.is_empty() or verts.size()<16 or indices.size()%3!=0:return []
 # Only adapt small interior sections. Skip large halls and exterior
 # batches as soon as the growing bounds rule them out.
 var bounds:=AABB(verts[0],Vector3.ZERO)
 for point in verts:
  bounds=bounds.expand(point)
  var span:Vector3=bounds.size
  if span.y>6. or span.x*span.z>FOOTPRINT or maxf(span.x,span.z)>16.:return []
 var result:Array=[]
 for source in _sources:
  var p:Vector3=source[1]
  if not bounds.has_point(p) or p.y-bounds.position.y<2.2:continue
  var value:=_fit(verts,indices,p,source[2])
  if value!=Vector2.ZERO:result.append([source[0],p,value])
 return result

func commit(results:Array):
 for row in results:
  var lamp=_lamps[row[0]].get_ref()
  if not lamp or fits.has(lamp) or not lamp.position.is_equal_approx(row[1]):continue
  var adjustment:Vector2=row[2]
  fits[lamp]={"anchor":row[1],"emitter":row[1]+Vector3.DOWN*adjustment.x,"gain":adjustment.y}
  _dirty=true

func sync(enabled:bool)->bool:
 if not _dirty and enabled==_active:return false
 _dirty=false
 _active=enabled
 for lamp in fits:
  if not is_instance_valid(lamp):continue
  var fit:Dictionary=fits[lamp]
  lamp.position=fit.emitter if enabled else fit.anchor
 return true

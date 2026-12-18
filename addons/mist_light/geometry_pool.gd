# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

extends RefCounted
## Static meshes share buffers. A moving instance changes the TLAS only.
## A skinned object owns its output vertices. Materials never enter this layer.
const BUILD=RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT
var rd:RenderingDevice
var slot:int
var top=RID()
var skin_pipe=RID()
var skin_shader=RID()
var mesh_cache={}
var palettes={}
var records={}
# Dynamic actors and ships are polled. An immobile batch only needs another
# read on visibility or tree changes. Keep one instance list across pose refits.
var _poll={}
var _visible:Array[RDAccelerationStructureInstance]=[]
var _list_dirty=true
var stats={"static_builds":0,"pose_builds":0,"scene_builds":0,"skins":0}
var capacity=0
var topology_dirty=true
var instance_dirty=true
var needs_sync=true
var fault=""
var epoch=0
var room_epoch=0
var room_mask=0
# IDs 0 and 1 retain the original opaque and skin behavior. Other IDs
# select the registered diffuse material in bounce.rgen.
func mark_reflector(id,channel):
 if not records.has(id):return false
 var rec=records[id]
 if rec.inst.id==1 or mesh_cache[rec.key].palette!=null:return false
 if rec.inst.id!=channel:
  rec.inst.id=channel
  topology_dirty=true
 return true

func initialize(device,sbt_slot):
 rd=device
 slot=sbt_slot
 var source=RDShaderSource.new()
 source.source_compute=FileAccess.get_file_as_string("res://addons/mist_light/skin.comp")
 var spirv=rd.shader_compile_spirv_from_source(source)
 if not spirv.compile_error_compute.is_empty():
  fault=spirv.compile_error_compute
  return false
 skin_shader=rd.shader_create_from_spirv(spirv)
 if not skin_shader:return false
 skin_pipe=rd.compute_pipeline_create(skin_shader)
 return skin_pipe.is_valid()

func store_buffer(bytes,handles):
 var buf=rd.storage_buffer_create(bytes.size(),bytes)
 handles.append(buf)
 return buf

func make_palette(skeleton,skin):
 var key=str(skeleton.get_instance_id())+"_"+str(skin.get_instance_id())
 if palettes.has(key):return palettes[key]
 var n=skin.get_bind_count()
 var ids=PackedInt32Array()
 var bind:Array[Transform3D]=[]
 for j in n:
  var idx=skin.get_bind_bone(j)
  if idx<0:idx=skeleton.find_bone(skin.get_bind_name(j))
  if idx<0 or idx>=skeleton.get_bone_count():
   fault="Invalid skin palette"
   return null
  ids.append(idx)
  bind.append(skin.get_bind_pose(j))
 var data={"key":key,"users":0,"skeleton":skeleton,"indices":ids,"bind":bind,"buffer":rd.storage_buffer_create(n*48+128),"dirty":true,"rev":0,"hook":Callable()}
 data.hook=mark_pose.bind(key)
 skeleton.skeleton_updated.connect(data.hook)
 palettes[key]=data
 return data

func mark_pose(key):
 if palettes.has(key):
  palettes[key].dirty=true
  needs_sync=true

func pose_changed(skeleton):
 for key in palettes:
  if palettes[key].skeleton==skeleton:mark_pose(key)

func upload_pose(p):
 var rig=p.skeleton
 if not is_instance_valid(rig):return
 var rows=PackedVector4Array()
 rows.resize(p.indices.size()*3+8)
 if rig.has_meta("room_planes"):
  var guard=rig.get_meta("room_planes")
  for i in mini(8,guard.size()):rows[p.indices.size()*3+i]=guard[i]
 for i in p.indices.size():
  var x:Transform3D=rig.get_bone_global_pose(p.indices[i])*p.bind[i]
  var b=x.basis
  rows[i*3]=Vector4(b.x.x,b.y.x,b.z.x,x.origin.x)
  rows[i*3+1]=Vector4(b.x.y,b.y.y,b.z.y,x.origin.y)
  rows[i*3+2]=Vector4(b.x.z,b.y.z,b.z.z,x.origin.z)
 var bytes=rows.to_byte_array()
 if p.get("last")==bytes:
  p.dirty=false
  return
 p.last=bytes
 rd.buffer_update(p.buffer,0,bytes.size(),bytes)
 p.rev+=1
 p.dirty=false
 stats.skins+=1

func skin_set(data,attributes,vb,palette):
 var ids=[store_buffer(attributes[Mesh.ARRAY_VERTEX].to_byte_array(),data.resources),
  store_buffer(attributes[Mesh.ARRAY_BONES].to_byte_array(),data.resources),
  store_buffer(attributes[Mesh.ARRAY_WEIGHTS].to_byte_array(),data.resources),palette.buffer,vb]
 var params:Array[RDUniform]=[]
 for i in ids.size():
  var u=RDUniform.new()
  u.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
  u.binding=i
  u.add_id(ids[i])
  params.append(u)
 var bindings=rd.uniform_set_create(params,skin_shader,0)
 data.resources.append(bindings)
 return bindings

func create_mesh(node,selection,palette,source_arrays:Array=[]):
 var geometry:Array[RDAccelerationStructureGeometry]=[]
 var data={"resources":[],"blas":RID(),"jobs":[],"palette":palette,"pose_rev":-1,"triangles":0,"users":0}
 var m=node.mesh
 var raw=not source_arrays.is_empty()
 for i in (1 if raw else m.get_surface_count()):
  if not selection.is_empty() and i not in selection:continue
  if not raw and m is ArrayMesh and m.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:continue
  var a=source_arrays if raw else m.surface_get_arrays(i)
  if a.is_empty() or a[Mesh.ARRAY_VERTEX]==null:continue
  var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var n=verts.size()
  if n<3:continue
  var deform=palette!=null and a[Mesh.ARRAY_BONES]!=null and a[Mesh.ARRAY_WEIGHTS]!=null
  var flags=BUILD | (RenderingDevice.BUFFER_CREATION_AS_STORAGE_BIT if deform else 0)
  var vb=rd.vertex_buffer_create(n*12,verts.to_byte_array(),flags)
  data.resources.append(vb)
  var g=RDAccelerationStructureGeometry.new()
  g.flags=RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
  g.vertex_buffer=vb
  g.vertex_stride=12
  g.vertex_count=n
  g.vertex_format=RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
  var count=n
  if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].size()>0:
   var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   count=ix.size()
   var ib=rd.index_buffer_create(count,RenderingDevice.INDEX_BUFFER_FORMAT_UINT32,ix.to_byte_array(),false,BUILD)
   data.resources.append(ib)
   g.index_buffer=ib
   g.index_count=count
  data.triangles+=count/3
  if deform:
   var stride=a[Mesh.ARRAY_BONES].size()/n
   if stride not in [4,8]:
    fault="Expected 4 or 8 weights"
    free_mesh(data)
    return null
   var bindings=skin_set(data,a,vb,palette)
   var push=PackedInt32Array([n,stride,palette.indices.size(),0]).to_byte_array()
   data.jobs.append({"set":bindings,"push":push,"groups":(n+127)/128,"vb":vb,"surface":i})
  geometry.append(g)
 if geometry.is_empty():
  fault="No triangle geometry for "+str(node.name)
  return null
 var flag=RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT if data.jobs.is_empty() else RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT
 data.blas=rd.blas_create(geometry,flag)
 if not data.blas:
  fault="Could not create BLAS"
  free_mesh(data)
  return null
 if data.jobs.is_empty():
  if rd.blas_build(data.blas)!=OK:fault="Static BLAS build failed"
  stats.static_builds+=1
 return data

func _refresh_fixed(id):
 if records.has(id):_poll[id]=true
func _detach_fixed(rec):
 if not rec.has("hook"):return
 var obj=rec.node.get_ref()
 if not obj:return
 if obj.visibility_changed.is_connected(rec.hook):obj.visibility_changed.disconnect(rec.hook)
 if obj.tree_exiting.is_connected(rec.hook):obj.tree_exiting.disconnect(rec.hook)

func register(node:MeshInstance3D,mask:int,soft_skin:bool=false,selection:Array=[],source_arrays:Array=[],fixed=false):
 if not is_instance_valid(node) or node.mesh==null or mask<1 or mask>255:return false
 var id=node.get_instance_id()
 if records.has(id):unregister(id)
 var palette=null
 if node.skin and not node.skeleton.is_empty():
  var rig=node.get_node_or_null(node.skeleton)
  if rig is Skeleton3D:
   palette=make_palette(rig,node.skin)
   if palette==null:return false
 var k=str(node.mesh.get_instance_id())+"_"+str(selection)
 if palette!=null:k+="_"+str(id)
 if not mesh_cache.has(k):
  var mesh=create_mesh(node,selection,palette,source_arrays)
  if not mesh:return false
  mesh_cache[k]=mesh
 var data=mesh_cache[k]
 data.users+=1
 if palette:palette.users+=1
 var inst=RDAccelerationStructureInstance.new()
 inst.blas=data.blas
 inst.mask=mask
 inst.id=1 if soft_skin else 0
 inst.transform=node.global_transform
 inst.flags=RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT
 inst.hit_sbt_range=slot
 records[id]={"node":weakref(node),"key":k,"inst":inst,"mesh_id":node.mesh.get_instance_id(),"selection":selection.duplicate(),"mask":mask,"active":node.is_visible_in_tree()}
 _poll[id]=true
 if fixed and not palette:
  var hook=_refresh_fixed.bind(id)
  records[id].hook=hook
  node.visibility_changed.connect(hook)
  node.tree_exiting.connect(hook)
 topology_dirty=true
 return fault.is_empty()

func free_mesh(data):
 if data.blas:rd.free_rid(data.blas)
 data.resources.reverse()
 for rid in data.resources:
  if rid:rd.free_rid(rid)

func unregister(id):
 if not records.has(id):return
 var k=records[id].key
 _detach_fixed(records[id])
 _poll.erase(id)
 records.erase(id)
 var palette=mesh_cache[k].palette
 mesh_cache[k].users-=1
 if mesh_cache[k].users==0:
  free_mesh(mesh_cache[k])
  mesh_cache.erase(k)
 if palette:
  palette.users-=1
  if palette.users==0:
   if is_instance_valid(palette.skeleton) and palette.skeleton.skeleton_updated.is_connected(palette.hook):
    palette.skeleton.skeleton_updated.disconnect(palette.hook)
   rd.free_rid(palette.buffer)
   palettes.erase(palette.key)
 topology_dirty=true

func sync_scene():
 var room_dirty=false
 for id in _poll.keys():
  var rec=records[id]
  if rec.has("hook"):_poll.erase(id)
  var obj=rec.node.get_ref()
  if not obj or not obj.is_inside_tree() or obj.mesh==null:
   unregister(id)
   continue
  if rec.mesh_id!=obj.mesh.get_instance_id():
   if not register(obj,rec.mask,rec.inst.id==1,rec.selection,[],rec.has("hook")):return false
   if rec.inst.id>=2:mark_reflector(id,rec.inst.id)
   continue
  var on=obj.is_visible_in_tree()
  if not on and not rec.active:continue
  var tr=obj.global_transform
  if tr!=rec.inst.transform or on!=rec.active:
   if on!=rec.active:_list_dirty=true
   if rec.mask&room_mask:room_dirty=true
   rec.inst.transform=tr
   rec.active=on
   instance_dirty=true
 if needs_sync or topology_dirty:
  for p in palettes.values():
   if p.dirty:upload_pose(p)
  var rebuild=[]
  for data in mesh_cache.values():
   if data.jobs.is_empty() or data.palette.rev==data.pose_rev:continue
   rebuild.append(data)
  if not rebuild.is_empty():
   var cl=rd.compute_list_begin()
   rd.compute_list_bind_compute_pipeline(cl,skin_pipe)
   for data in rebuild:
    for job in data.jobs:
     rd.compute_list_bind_uniform_set(cl,job.set,0)
     rd.compute_list_set_push_constant(cl,job.push,16)
     rd.compute_list_dispatch(cl,job.groups,1,1)
   rd.compute_list_end()
   for data in rebuild:
    if rd.blas_build(data.blas)!=OK:
     fault="Skinned BLAS build failed"
     return false
    data.pose_rev=data.palette.rev
    stats.pose_builds+=1
   instance_dirty=true
  needs_sync=false
 if not topology_dirty and not instance_dirty:return true
 if records.size()>capacity or not top:
  if top:rd.free_rid(top)
  capacity=maxi(16,nearest_po2(records.size()))
  top=rd.tlas_create(capacity,0)
 if topology_dirty or _list_dirty:
  _visible.clear()
  for r in records.values():
   if r.active:_visible.append(r.inst)
  _list_dirty=false
 if rd.tlas_build(top,_visible)!=OK:
  fault="TLAS build failed"
  return false
 stats.scene_builds+=1
 epoch+=1
 if room_dirty or topology_dirty:room_epoch+=1
 topology_dirty=false
 instance_dirty=false
 return true

func release():
 if top:rd.free_rid(top)
 top=RID()
 for rec in records.values():_detach_fixed(rec)
 _poll.clear()
 _visible.clear()
 for data in mesh_cache.values():free_mesh(data)
 mesh_cache.clear()
 records.clear()
 for p in palettes.values():
  if is_instance_valid(p.skeleton) and p.skeleton.skeleton_updated.is_connected(p.hook):
   p.skeleton.skeleton_updated.disconnect(p.hook)
  rd.free_rid(p.buffer)
 palettes.clear()
 if skin_pipe:rd.free_rid(skin_pipe)
 if skin_shader:rd.free_rid(skin_shader)

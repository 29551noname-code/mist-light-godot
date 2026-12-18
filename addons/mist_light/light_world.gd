# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
# Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

extends RefCounted
## Public facade for a Godot 4.8 Forward+ camera, a directional light and/or
## five independent point lights. Casters and receivers register separately.
const RayPass=preload("res://addons/mist_light/ray_pass.gd")
var emitters=preload("res://addons/mist_light/emitter_clearance.gd").new()
var camera:Camera3D
var sun:DirectionalLight3D
var bulb:OmniLight3D
var rays
var available=false
var enabled=false
var reason=""
var cast_mask=255
var sun_distance=40.
var contact_radius=.22
var samples_per_pass=2
var max_passes=16
# 0 previous path, 1 binary point shadows, 2 adaptive motion.
var quality=2
# Set once before setup. Geometry, depth and colour stay at the viewport dimensions.
var visibility_scale=1.0
# Rendering surfaces may have a different size from the stretched UI canvas.
# Optional explicit dimensions, fixed for the lifetime of this compositor.
var visibility_size=Vector2i.ZERO
var temporal=true
var _cut=0
## Preserve detail in the world-space volume surrounding the main actor.
var focus_target:Node3D
var companion_target:Node3D
var pair_filter=false
var focus_offset=Vector3(0.,1.,0.)
var focus_extents=Vector3(1.24,.994,1.24)
func set_focus(target:Node3D,offset=Vector3(0.,1.,0.),extents=Vector3(1.24,.994,1.24)):
 focus_target=target
 focus_offset=offset
 focus_extents=extents.abs()
 invalidate()

# Baked only in space, never in light energy. Probe and material colors are linear.
var indirect=true
var bounce_strength=1.
var probe_rays=128
var room_min=Vector3(-3.,.105,-1.36)
var room_max=Vector3(3.,3.05,2.82)
var _reflectors=[]
var _room_stamp=[]
var _room_rev=0
var _room_mask=0

func set_bounce_volume(lower:Vector3,upper:Vector3,mask:int):
 if not (upper.x>lower.x and upper.y>lower.y and upper.z>lower.z and mask>0 and mask<=255):return false
 room_min=lower
 room_max=upper
 centre_probes((lower+upper)*.5)
 _room_mask=mask
 _room_stamp=[]
 if available:
  rays.pool.room_mask=mask
  if not rays.bounce.ready:
   if not rays.bounce.prepare(rays.rd):
    push_warning("Indirect unavailable: "+rays.bounce.fault)
    rays.bounce.release()
    return false
 _old_vectors=[]
 return available

func set_reflector(obj:MeshInstance3D,local_normal:Vector3,linear_rgb:Vector3,shared=false,reverse=0):
 if not available or not is_instance_valid(obj) or local_normal.is_zero_approx():return false
 var id=obj.get_instance_id()
 if not _casters.has(id) or (_casters[id].mask&_room_mask)==0:return false
 var slot=-1
 for i in _reflectors.size():
  var m=_reflectors[i].node.get_ref()
  if m==obj:slot=i;break
  if not m and slot<0 and not _reflectors[i].shared:slot=i
 if slot<0:slot=_reflectors.size()
 if slot>=8:return false
 if not rays.pool.mark_reflector(id,2+slot):return false
 var data={"node":weakref(obj),"shared":shared,"reverse":float(reverse),"normal":local_normal.normalized(),"color":linear_rgb.clamp(Vector3.ZERO,Vector3.ONE)}
 if slot==_reflectors.size():_reflectors.append(data)
 else:_reflectors[slot]=data
 _room_stamp=[]
 _old_vectors=[]
 return true

func _use_room():
 return enabled and indirect and _room_mask!=0 and not _reflectors.is_empty() and rays.bounce.ready and bounce_strength>.0

func _power(lamp,active,last):
 if not active:return Vector4.ZERO
 var linear=lamp.light_color.srgb_to_linear()*lamp.light_energy
 return Vector4(linear.r,linear.g,linear.b,last)

# Preserve the public room grid for the background. Snap the inner grid to
# full cells, with hysteresis: no camera-dependent resampling at rest.
var local_min=Vector3.ZERO
var local_span=Vector3.ONE
var _local_zone=[]
var secondary_lamps=[]
var moving_guide
var _guide_sample=[]
var wall_gain=1.
var feedback=.9
var extra_limit=12

func centre_probes(at:Vector3):
 var bounds=room_max-room_min
 if not available:return
 # Divide the entire room into whole cells. The last snap against a wall
 # must keep all overlapping probe positions on their previous lattice.
 var cells=Vector3(rays.bounce.SIZE-Vector3i.ONE)
 var spacing=bounds/((bounds/Vector3(1.,.9,1.)).ceil().max(cells))
 var span=(spacing*cells).min(bounds)
 # An exactly fitting axis can round room_max - span below room_min.
 # Reversed clamp bounds made the origin alternate every frame at rest.
 var last_origin=(room_max-span).max(room_min)
 var target=(at-.5*span).clamp(room_min,last_origin)
 var changed=_local_zone!=[room_min,room_max]
 var pivot=local_min
 for i in 3:
  if changed or absf(target[i]-pivot[i])>spacing[i]*1.15:
   pivot[i]=room_min[i]+roundf((target[i]-room_min[i])/spacing[i])*spacing[i]
 local_min=pivot.clamp(room_min,last_origin)
 local_span=span
 _local_zone=[room_min,room_max]

func _sample_guide(data:PackedVector4Array):
 # Sub-centimetre guide jitter must not refresh all static bounces.
 # Only the indirect term is held; direct lighting and shadows stay live.
 var index=local_slot(moving_guide)
 if index<0 or data[4+index].w==.0:
  _guide_sample=[]
  return
 var pos=data[4+index]
 var flux=data[9+index]
 if _guide_sample.size()==3 and _guide_sample[0]==index:
  if pos.distance_squared_to(_guide_sample[1])<.0064 and flux.distance_squared_to(_guide_sample[2])<.0016:
   data[4+index]=_guide_sample[1]
   data[9+index]=_guide_sample[2]
   return
 _guide_sample=[index,pos,flux]

func _sync_room():
 if not _use_room():
  _room_stamp=[]
  return
 var mask=cast_mask&_room_mask
 var step=(room_max-room_min)/Vector3(rays.bounce.SIZE-Vector3i.ONE)
 var d:Vector3=_old_vectors[1]
 var data=PackedVector4Array([Vector4(room_min.x,room_min.y,room_min.z,mask),Vector4(step.x,step.y,step.z,sun_distance),
  Vector4(d.x,d.y,d.z,sun_distance),_power(sun,_active(sun),1.)])
 data.append_array(_old_vectors[2])
 for lamp in _points:
  var on=_active(lamp)
  data.append(_power(lamp,on,lamp.omni_attenuation if on else .0))
 _sample_guide(data)
 data.resize(58)
 for i in _reflectors.size():
  var r=_reflectors[i]
  var normal:Vector3=r.normal
  # The shared signature belongs to all batches with this material.
  # TLAS membership, not the first section's visibility, selects the hits.
  if not r.shared:
   var node=r.node.get_ref()
   if not node or not node.is_inside_tree() or not node.is_visible_in_tree():continue
   normal=(node.global_basis.inverse().transposed()*normal).normalized()
  data[14+i]=Vector4(normal.x,normal.y,normal.z,r.reverse)
  data[22+i]=Vector4(r.color.x,r.color.y,r.color.z,.0)
 var spacing=local_span/Vector3(rays.bounce.SIZE-Vector3i.ONE)
 data[30]=Vector4(local_min.x,local_min.y,local_min.z,.0)
 data[31]=Vector4(spacing.x,spacing.y,spacing.z,.0)
 var n=0
 for lamp in secondary_lamps:
  if n>=mini(12,extra_limit):break
  if not _active(lamp) or lamp in _points:continue
  var pos=lamp.global_position
  data[32+n]=Vector4(pos.x,pos.y,pos.z,lamp.omni_range)
  data[44+n]=_power(lamp,true,lamp.omni_attenuation)
  n+=1
 data[56]=Vector4(n,wall_gain,feedback,.0)
 var count=probe_rays if probe_rays in [64,128,256] else 64
 var state=[rays.pool.room_epoch,data,count]
 if state==_room_stamp:return
 _room_stamp=state
 _room_rev+=1
 rays.request_room(_room_rev,data.to_byte_array(),count,rays.pool.room_epoch)


var revision=0
var _materials={}
var _casters={}
var _native_state=[]
var strand_pass
var _previous_compositor
var _compositor
var _sun_shadows=false
const MAX_POINTS=5
var _points=[null,null,null,null,null]
var _original=[false,false,false,false,false]
var _epochs=PackedInt32Array([0,0,0,0,0,0,0])
var _groups=[]
var _base=[]
var _dirty=true
var _old_vectors=[]

func setup(view:Camera3D,directional:DirectionalLight3D=null,local:OmniLight3D=null,try_rt=true):
 camera=view
 sun=directional
 if sun:_sun_shadows=sun.shadow_enabled
 if local:_assign(0,local)
 _previous_compositor=camera.compositor
 if try_rt:
  rays=RayPass.new()
  var dims=Vector2i(camera.get_viewport().get_visible_rect().size)
  dims=Vector2i((Vector2(dims)*clampf(visibility_scale,.5,1.)).round())
  if visibility_size.x>0 and visibility_size.y>0:dims=visibility_size
  if rays.prepare(dims):
   _compositor=Compositor.new()
   var effects:Array[CompositorEffect]=[]
   if _previous_compositor:effects.append_array(_previous_compositor.compositor_effects)
   effects.append(rays)
   strand_pass=preload("res://addons/mist_light/strand_pass.gd").new()
   if strand_pass.prepare(rays.rd):
    effects.append(strand_pass)
   else:
    strand_pass.release()
    strand_pass=null
   _compositor.compositor_effects=effects
   camera.compositor=_compositor
   available=true
  else:
   reason=rays.fault if rays.fault!="" else "RT initialization failed"
   rays.release()
   rays=null
 set_enabled(available)
 return available

func set_enabled(value):
 enabled=available and value
 if rays:rays.enabled=enabled
 if strand_pass and not enabled:strand_pass.enabled=false
 if is_instance_valid(sun):sun.shadow_enabled=false if enabled else _sun_shadows
 for i in MAX_POINTS:
  if is_instance_valid(_points[i]):_points[i].shadow_enabled=false if enabled else _original[i]
 _old_vectors=[]
 _native_state=[]
 invalidate()

func _assign(slot,light):
 var old=_points[slot]
 if is_instance_valid(old):old.shadow_enabled=_original[slot]
 _points[slot]=light
 _original[slot]=light.shadow_enabled if is_instance_valid(light) else false
 if enabled and is_instance_valid(light):light.shadow_enabled=false
 if slot==0:bulb=light
 _old_vectors=[]

## Primary slot, kept compatible with the original API.
func set_local_light(other:OmniLight3D):
 if is_instance_valid(bulb) and bulb==other:return
 if is_instance_valid(other):
  var previous=_points.find(other)
  if previous>0:_assign(previous,null)
 _assign(0,other)

## Returns a stable index or -1 if full. An overflow light keeps native shadows.
func add_local_light(light:OmniLight3D):
 if not is_instance_valid(light):return -1
 var existing=_points.find(light)
 if existing>=0:return existing
 for i in MAX_POINTS:
  if not is_instance_valid(_points[i]):
   _assign(i,light)
   return i
 return -1

func local_slot(light:OmniLight3D)->int:
 return _points.find(light) if is_instance_valid(light) else -1

func remove_local_light(light:OmniLight3D):
 if not is_instance_valid(light):return false
 var index=_points.find(light)
 if index<0:return false
 _assign(index,null)
 return true

func _active(light):
 return is_instance_valid(light) and light.is_inside_tree() and light.is_visible_in_tree() and light.light_energy>0.00001

func pose_changed(skeleton:Skeleton3D):
 if available:rays.pool.pose_changed(skeleton)

func track(obj:MeshInstance3D,mask=1,skin_response=false,surfaces:Array=[],source_arrays:Array=[],fixed=false):
 if not is_instance_valid(obj) or not obj.mesh or mask<1 or mask>255:return false
 var id=obj.get_instance_id()
 if not _casters.has(id):_casters[id]={"node":weakref(obj),"original":obj.cast_shadow,"mask":mask}
 _casters[id].mask=mask
 _native_state=[]
 if not available:return true
 if not rays.pool.register(obj,mask,skin_response,surfaces,source_arrays,fixed):
  _fail(rays.pool.fault)
  return false
 return true

func untrack(obj):
 var id=obj.get_instance_id()
 if _casters.has(id):
  obj.cast_shadow=_casters[id].original
  _casters.erase(id)
 if available:rays.pool.unregister(id)
 for r in _reflectors:
  if r.node.get_ref()==obj:r.node=weakref(null)

func add_receiver(material:ShaderMaterial):
 if material==null:return
 _materials[material.get_instance_id()]=weakref(material)
 if available:
  material.set_shader_parameter("ml_field",rays.field)
  material.set_shader_parameter("ml_additional",rays.additional)
 _old_vectors=[]

func remove_receiver(material):
 _materials.erase(material.get_instance_id())
 material.set_shader_parameter("ml_field",null)
 material.set_shader_parameter("ml_additional",null)
 material.set_shader_parameter("ml_rt",false)
 material.set_shader_parameter("ml_room",null)
 material.set_shader_parameter("ml_indirect",.0)

func invalidate():
 _dirty=true
 _cut+=1

func _fail(msg):
 reason=msg
 push_warning("Mist light: "+msg)
 set_enabled(false)
 available=false
 _sync_materials()

func _sync_materials():
 var d=sun.global_basis.z.normalized() if is_instance_valid(sun) else Vector3.UP
 var positions=PackedVector4Array()
 for i in MAX_POINTS:
  var lamp=_points[i]
  var p=lamp.global_position if _active(lamp) else Vector3.ZERO
  var distance=lamp.omni_range if _active(lamp) else .0
  positions.append(Vector4(p.x,p.y,p.z,distance))
 var first=positions[0]
 var gi=_use_room()
 var config=[enabled,d,positions,is_instance_valid(sun),gi,bounce_strength,room_min,room_max,local_min,local_span]
 if config==_old_vectors:return
 var full=_old_vectors.size()!=config.size()
 var controls=full or _old_vectors[0]!=config[0] or _old_vectors[3]!=config[3]
 var sun_moved=full or _old_vectors[1]!=config[1]
 var lamp_moved=full or _old_vectors[2]!=config[2]
 var volume=full or _old_vectors[4]!=config[4] or _old_vectors[5]!=config[5] or _old_vectors[6]!=config[6] or _old_vectors[7]!=config[7]
 var local_changed=volume or _old_vectors[8]!=config[8] or _old_vectors[9]!=config[9]
 _old_vectors=config
 for id in _materials.keys():
  var m=_materials[id].get_ref()
  if not m:
   _materials.erase(id)
   continue
  if controls:
   m.set_shader_parameter("ml_rt",enabled)
   m.set_shader_parameter("ml_has_sun",config[3])
  if sun_moved:m.set_shader_parameter("ml_sun",d)
  if lamp_moved:
   m.set_shader_parameter("ml_lamp",Vector3(first.x,first.y,first.z))
   m.set_shader_parameter("ml_points",positions)
  if volume:
   m.set_shader_parameter("ml_indirect",bounce_strength if gi else .0)
   if gi:
    m.set_shader_parameter("ml_room",rays.bounce.atlas)
    m.set_shader_parameter("ml_min",room_min)
    m.set_shader_parameter("ml_inverse_span",Vector3.ONE/(room_max-room_min))
  if gi and local_changed:
   m.set_shader_parameter("ml_near_min",local_min)
   m.set_shader_parameter("ml_near_extent",Vector3.ONE/local_span)
func _restore_native():
 var state=[enabled,cast_mask]
 if state==_native_state:return
 for id in _casters.keys():
  var row=_casters[id]
  var obj=row.node.get_ref()
  if not obj:_casters.erase(id);continue
  obj.cast_shadow=row.original if enabled or (row.mask&cast_mask)!=0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 _native_state=state

func sync():
 _restore_native()
 _sync_materials()
 if not enabled:return
 if rays.fault!="" or not rays.pool.sync_scene():
  _fail(rays.fault if rays.fault!="" else rays.pool.fault)
  return
 _sync_room()
 var eye=camera.get_camera_transform()
 var dims=camera.get_viewport().get_visible_rect().size
 var ortho=camera.projection==Camera3D.PROJECTION_ORTHOGONAL
 var o=camera.project_position(dims*.5,1.)
 var x=camera.project_position(Vector2(dims.x,dims.y*.5),1.)-o
 var y=camera.project_position(Vector2(dims.x*.5,.0),1.)-o
 var z=-eye.basis.z if ortho else o-eye.origin
 var pos=o-z if ortho else eye.origin
 var d:Vector3=_old_vectors[1]
 var positions:PackedVector4Array=_old_vectors[2]
 var on=_active(sun)
 var radius=tan(deg_to_rad(sun.light_angular_distance*.5)) if on else .0
 var camera_data=PackedFloat32Array([
  pos.x,pos.y,pos.z,camera.near,x.x,x.y,x.z,camera.far,y.x,y.y,y.z,float(ortho),z.x,z.y,z.z,sun_distance])
 var focused=quality==2 and is_instance_valid(focus_target) and focus_target.is_inside_tree()
 var center=focus_target.global_position+focus_offset if focused else Vector3.ZERO
 var has_partner=pair_filter and focused and is_instance_valid(companion_target) and companion_target.is_visible_in_tree()
 var partner=companion_target.global_position+Vector3.UP*.94 if has_partner else Vector3.ZERO
 var paired=1. if has_partner else .0 if pair_filter else -1.
 if strand_pass:
  # FSR2 has already requested skinned motion and depth in Forward+.
  # Leave native MSAA, still photography and other cameras untouched.
  var vp=camera.get_viewport()
  var active=focused and temporal and pair_filter and vp.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and vp.msaa_3d==Viewport.MSAA_DISABLED
  if strand_pass.enabled!=active:
   strand_pass.enabled=active
   invalidate()
  if active:strand_pass.targets(center,focus_target.is_visible_in_tree(),partner,has_partner,_cut)
 var base=[camera_data,rays.pool.epoch,dims,cast_mask,samples_per_pass,max_passes,quality,temporal,focused,center,focus_extents,partner,paired]
 var groups=[[d,radius,on],contact_radius]
 var params=camera_data.duplicate()
 params.append_array(PackedFloat32Array([d.x,d.y,d.z,radius,cast_mask,1. if on else .0,positions[0].w,contact_radius]))
 var ranges=PackedFloat32Array()
 for i in MAX_POINTS:
  var p=positions[i]
  var size=_points[i].light_size if p.w>0. else .0
  groups.append([p,size])
  params.append_array(PackedFloat32Array([p.x,p.y,p.z,size]))
  if i>0:ranges.append(p.w)
 params.append_array(ranges)
 params.append_array(PackedFloat32Array([center.x,center.y,center.z,1. if focused else 0.,focus_extents.x,focus_extents.y,focus_extents.z,0.,partner.x,partner.y,partner.z,paired]))
 var full=_dirty or base!=_base
 if not full and groups==_groups:return
 # Version counters persist over multiple sync calls between two rendered frames.
 for i in 7:
  if full or groups[i]!=_groups[i]:_epochs[i]+=1
 _base=base
 _groups=groups
 _dirty=false
 revision+=1
 rays.request(revision,params,clampi(samples_per_pass,1,32),clampi(max_passes,1,96),_epochs.duplicate(),quality,temporal,_cut,groups,rays.pool.epoch)

func settled():
 return not enabled or (rays.settled(revision) and (not _use_room() or rays.room_rev==_room_rev))

func report():
 if not available:return {"backend":"shadow map","reason":reason}
 var counts=rays.pool.stats.duplicate()
 if strand_pass:counts["strand_frames"]=strand_pass.passes
 counts.merge({"backend":"vulkan_rt" if enabled else "shadow map","revision":revision,"passes":rays.passes,"samples":samples_per_pass*max_passes,
 "point_slots":_points.map(func(p):return _active(p)),"channel_passes":Array(rays.channel_passes),"motion_passes":rays.motion_passes,"quality":quality,"temporal":temporal,"history_frames":rays.history_frames,"indirect":_use_room(),"room_updates":rays.bounce.updates,
 "probe_relights":rays.bounce.relights,"probe_near_only":rays.bounce.near_only,"probe_rebuilds":rays.bounce.rebuilt,
 "bounce_extra":secondary_lamps.size(),"instances":rays.pool.records.size(),"unique_meshes":rays.pool.mesh_cache.size()})
 return counts

func release():
 set_enabled(false)
 cast_mask=255
 _restore_native()
 _casters.clear()
 for handle in _materials.values().duplicate():
  var m=handle.get_ref()
  if m:remove_receiver(m)
 if camera and camera.compositor==_compositor:camera.compositor=_previous_compositor
 if strand_pass:strand_pass.release()
 strand_pass=null
 if rays:rays.release()
 rays=null
 available=false

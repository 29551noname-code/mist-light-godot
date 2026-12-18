# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
# Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

extends CompositorEffect
## One instance per camera, attached to Camera3D.compositor. The drawing thread
## only sees snapshots of parameters and handles, never nodes from the scene.
const Pool=preload("res://addons/mist_light/geometry_pool.gd")
var pool=Pool.new()
var bounce=preload("res://addons/mist_light/bounce_grid.gd").new()
var _pending={}
var room_rev=-1

func request_room(key,bytes,count,geometry):
 _gate.lock()
 _pending={"geometry":geometry,"rev":key,"bytes":bytes,"count":count,"top":pool.top}
 _gate.unlock()
var rd:RenderingDevice
var field=Texture2DRD.new()
var texture=RID()
var additional=Texture2DRD.new()
var extra_texture=RID()
const PARAM_BYTES=304
var _ages=PackedInt32Array([0,0,0,0,0,0,0])
var _epochs=PackedInt32Array([-1,-1,-1,-1,-1,-1,-1])
var channel_passes=PackedInt32Array([0,0,0,0,0,0,0])
var resolution=Vector2i.ZERO
var _pipe=RID()
var _shader=RID()
var _sbt=RID()
var _sampler=RID()
var _params=RID()
var _sequence=RID()
var economy_motion=false
var stable_lamps=false
var _binding=RID()
var _bound_top=RID()
var _bound_depth=RID()
var _gate=Mutex.new()
var _request={}
var _last=-1
var _batch=0
var _active=true
var passes=0
var motion_passes=0
var resolve_passes=0
var _filter_shader=RID()
var _filter_pipe=RID()
var _filter_set=RID()
var _raw_a=RID()
var _raw_b=RID()
var _use_raw=false
var _after_motion=false
var _history=RID()
var _h_page=0
var _prev={}
var history_frames=0
var measure=false
var frame_projection=true
var projection_reports=0
var projection_trace=false
var stamp={}
var sample_stages=false
func _previous_cost():
 stamp={}
 var markers={}
 var stages=[]
 var tag=-1
 for i in rd.get_captured_timestamps_count():
  var label=rd.get_captured_timestamp_name(i)
  if sample_stages:stages.append([label,rd.get_captured_timestamp_gpu_time(i)])
  if label.begins_with("Mist.id."):tag=int(label.trim_prefix("Mist.id."))
  if label.begins_with("Mist."):markers[label]=rd.get_captured_timestamp_gpu_time(i)
 if markers.has("Mist.start") and markers.has("Mist.end"):
  var t=markers["Mist.start"]
  var t1=markers.get("Mist.traced",markers["Mist.end"])
  var gi=float(markers.get("Mist.room_done",0)-markers.get("Mist.room_start",0))*.000001
  stamp={"run":tag,"room":gi,"frame":rd.get_captured_timestamps_frame(),"trace":float(t1-t)*.000001,"filter":float(markers["Mist.end"]-t1)*.000001,"gpu":float(markers["Mist.end"]-t)*.000001}
  if sample_stages:stamp.stages=stages
var fault=""

func _init():
 effect_callback_type=EFFECT_CALLBACK_TYPE_PRE_OPAQUE
 access_resolved_depth=true
 # The visibility filter reconstructs normals from depth.
 needs_normal_roughness=false

func prepare(size):
 resolution=size
 rd=RenderingServer.get_rendering_device()
 if rd==null or not rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE):
  fault="Vulkan RT unavailable"
  return false
 var src=RDShaderSource.new()
 src.source_raygen=FileAccess.get_file_as_string("res://addons/mist_light/visibility.rgen")
 var shared="#version 460\n#extension GL_EXT_ray_tracing : require\nlayout(location=0) rayPayloadInEXT vec2 hit;\n"
 src.source_closest_hit=shared+"void main(){hit=vec2(gl_HitTEXT,gl_InstanceCustomIndexEXT==1?1.:0.);}"
 src.source_miss=shared+"void main(){hit=vec2(-1.,0.);}"
 var code=rd.shader_compile_spirv_from_source(src)
 for error in [code.compile_error_raygen,code.compile_error_miss,code.compile_error_closest_hit]:
  if error!="":
   fault=error
   return false
 _shader=rd.shader_create_from_spirv(code)
 if not _shader:return false
 var stage=RDPipelineShader.new()
 stage.shader=_shader
 var group=RDHitGroup.new()
 group.closest_hit_shader=stage
 _pipe=rd.raytracing_pipeline_create([stage],[stage],[group],1)
 if not _pipe:return false
 _sbt=rd.hit_sbt_create(_pipe,1)
 if not _sbt:return false
 var slot=rd.hit_sbt_range_alloc(_sbt,1)
 if rd.hit_sbt_range_update(_sbt,slot,0,PackedInt32Array([0]))!=OK:return false
 if not pool.initialize(rd,slot):
  fault=pool.fault
  return false
 _params=rd.storage_buffer_create(PARAM_BYTES)
 var sequence=FileAccess.get_file_as_bytes("res://addons/mist_light/disk_sequence.bin")
 if sequence.size()!=16384:
  fault="Invalid disk_sequence.bin"
  return false
 _sequence=rd.storage_buffer_create(sequence.size(),sequence)
 if not _sequence:return false
 _sampler=rd.sampler_create(RDSamplerState.new())
 var fmt=RDTextureFormat.new()
 fmt.format=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
 fmt.width=size.x
 fmt.height=size.y
 fmt.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 texture=rd.texture_create(fmt,RDTextureView.new())
 if not texture:return false
 rd.texture_clear(texture,Color.WHITE,0,1,0,1)
 field.texture_rd_rid=texture
 extra_texture=rd.texture_create(fmt,RDTextureView.new())
 if not extra_texture:return false
 rd.texture_clear(extra_texture,Color.WHITE,0,1,0,1)
 additional.texture_rd_rid=extra_texture
 # Two pages of depth and 8 normalized visibility channels, 12 bytes/pixel/page.
 _history=rd.storage_buffer_create(size.x*size.y*24)
 if not _history:return false
 # Raw visibility is a normalized fraction. Preserve half-float
 # precision for the two resolved outputs and the temporal filter.
 fmt.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
 _raw_a=rd.texture_create(fmt,RDTextureView.new())
 _raw_b=rd.texture_create(fmt,RDTextureView.new())
 if not _raw_a or not _raw_b:return false
 var compute=RDShaderSource.new()
 compute.source_compute=FileAccess.get_file_as_string("res://addons/mist_light/visibility_filter.comp")
 var compiled=rd.shader_compile_spirv_from_source(compute)
 if not compiled.compile_error_compute.is_empty():
  fault=compiled.compile_error_compute
  return false
 _filter_shader=rd.shader_create_from_spirv(compiled)
 if not _filter_shader:return false
 _filter_pipe=rd.compute_pipeline_create(_filter_shader)
 return _filter_pipe.is_valid()

func request(serial,values,n,batches,epochs,quality,temporal,cut,groups,geometry):
 _gate.lock()
 _request={"geometry":geometry,"temporal":temporal,"cut":cut,"groups":groups,"quality":quality,"epochs":epochs,"rev":serial,"values":values,"top":pool.top,"samples":n,"limit":batches}
 _gate.unlock()

func settled(serial):
 return _last==serial and _batch>=_request.get("limit",1)

func uniform_arg(type,index,items):
 var u=RDUniform.new()
 u.uniform_type=type
 u.binding=index
 for rid in items:u.add_id(rid)
 return u

func bind(depth,top):
 if _bound_top==top and _bound_depth==depth and rd.uniform_set_is_valid(_binding) and rd.uniform_set_is_valid(_filter_set):return true
 if rd.uniform_set_is_valid(_binding):rd.free_rid(_binding)
 if rd.uniform_set_is_valid(_filter_set):rd.free_rid(_filter_set)
 _bound_top=top
 _bound_depth=depth
 _binding=rd.uniform_set_create([
  uniform_arg(RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE,0,[top]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,1,[_sampler,depth]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,2,[texture]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,4,[extra_texture]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,5,[_raw_a]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,6,[_raw_b]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,7,[_sequence]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,3,[_params])],_shader,0)
 _filter_set=rd.uniform_set_create([
  uniform_arg(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,0,[_sampler,depth]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,1,[_raw_a]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,2,[_raw_b]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,3,[texture]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_IMAGE,4,[extra_texture]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,5,[_params]),
  uniform_arg(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,6,[_history])],_filter_shader,0)
 return _binding.is_valid() and _filter_set.is_valid()

func xyz(w,i):
 return Vector3(w[i],w[i+1],w[i+2])

func temporal_mask(job,w):
 if _prev.is_empty() or _prev.cut!=job.cut:return 0
 var old=_prev.words
 if old[20]!=w[20] or old[11]!=w[11] or old[3]!=w[3] or old[7]!=w[7]:return 0
 if xyz(old,0).distance_to(xyz(w,0))>.65 or xyz(old,12).dot(xyz(w,12))<.97:return 0
 if xyz(old,48).distance_to(xyz(w,48))>.18:return 0
 var mask=0
 for i in 7:
  if job.groups[i]==_prev.groups[i]:mask|=1<<i
 return mask

func resolve(words,strength,job,save,mask):
 var old=words if mask==0 else _prev.words
 var shift=xyz(old,48)-xyz(words,48)
 var ctl=PackedFloat32Array([words[3],words[7],words[11],strength])
 ctl.append_array(old.slice(0,16))
 ctl.append_array(PackedFloat32Array([shift.x,shift.y,shift.z,mask, _h_page,1 if save else 0,1 if mask!=0 and _prev.geometry==job.geometry else 0,0]))
 var constants=ctl.to_byte_array()
 var cl=rd.compute_list_begin()
 rd.compute_list_bind_compute_pipeline(cl,_filter_pipe)
 rd.compute_list_bind_uniform_set(cl,_filter_set,0)
 rd.compute_list_set_push_constant(cl,constants,constants.size())
 rd.compute_list_dispatch(cl,(resolution.x+7)/8,(resolution.y+7)/8,1)
 rd.compute_list_end()
 resolve_passes+=1
 if save:
  _prev={"geometry":job.geometry,"cut":job.cut,"groups":job.groups,"words":words,"view":job.values.slice(0,16)}
  _h_page=1-_h_page
  if mask!=0:history_frames+=1

func use_depth_camera(data,words):
 # The depth attachment was rendered with the render thread's jittered
 # projection. Camera3D.project_position only describes the unjittered view.
 # Reconstruct rays in that exact sample space, keeping a frame's basis
 # with its history. RD already applies the vertical flip to the projection.
 if not frame_projection or words[11]>.5:return
 var frame=data.get_render_scene_data()
 if not frame:return
 var proj:Projection=frame.get_cam_projection()
 if absf(proj.z.w+1.)>.0001 or absf(proj.x.x)<.001 or absf(proj.y.y)<.001:return
 var eye:Transform3D=frame.get_cam_transform()
 var right:=eye.basis.x/proj.x.x
 var up:=eye.basis.y/absf(proj.y.y)
 var center:Vector3=-eye.basis.z+right*proj.z.x+up*(proj.z.y*signf(proj.y.y))
 if projection_trace and projection_reports<8:
  print("RAY_PROJECTION ",proj.x.x," ",proj.y.y," ",proj.z," origin_delta ",eye.origin.distance_to(xyz(words,0))," forward_delta ",center-xyz(words,12))
  projection_reports+=1
 for i in 3:
  words[i]=eye.origin[i]
  words[4+i]=right[i]
  words[8+i]=up[i]
  words[12+i]=center[i]

func _render_callback(pass_type,data):
 if not _active or pass_type!=EFFECT_CALLBACK_TYPE_PRE_OPAQUE:return
 _gate.lock()
 var job=_request
 var next_room=_pending
 _pending={}
 _gate.unlock()
 if not next_room.is_empty():
  if measure:rd.capture_timestamp("Mist.room_start")
  if not bounce.update(next_room.top,next_room.bytes,next_room.count,next_room.geometry):
   fault=bounce.fault
   return
  room_rev=next_room.rev
  if measure:rd.capture_timestamp("Mist.room_done")
 if job.is_empty():return
 var buffers=data.get_render_scene_buffers()
 if not buffers:return
 var depth=buffers.get_depth_layer(0)
 if not depth:return
 if depth!=_bound_depth or job.top!=_bound_top:_prev={}
 var changed=0
 if job.rev!=_last or depth!=_bound_depth:
  for i in 7:
   if _epochs[i]!=job.epochs[i] or depth!=_bound_depth:
    changed|=1<<i
    _ages[i]=0
  _epochs=job.epochs
  _batch=0
  _last=job.rev
 if _batch>=job.limit:return
 if not bind(depth,job.top):
  fault="Ray bindings unavailable"
  return
 var mask=0
 for i in 7:
  if _ages[i]<job.limit:mask|=1<<i
 var words:PackedFloat32Array=job.values.duplicate()
 use_depth_camera(data,words)
 # Only issue a preview if geometry or view invalidated every channel.
 # The next accumulation starts from zero, never from a filtered estimate.
 var adaptive=job.quality==2 and job.samples==2 and job.limit>=4 and words[51]>.5
 var preview=adaptive and changed==127
 var smooth=adaptive and mask==127 and (preview or _after_motion or (_use_raw and _ages[0]==1))
 var save=preview and job.temporal
 var reuse=temporal_mask(job,words) if save else 0
 if not save:_prev={}
 # Lock the noise pattern on a stationary view. Change phase for moving views.
 if reuse!=0:
  # Subpixel AA jitter changes the depth projection, even at rest. Use the
  # unjittered view to distinguish that from real camera movement.
  words[55]=float(motion_passes%8+1) if _prev.view!=job.values.slice(0,16) else -1.
 # Match both subjects to the actual history page, including skipped frames.
 var peer=Vector3.ZERO
 var peer_valid=false
 if reuse!=0 and words[59]>.5 and _prev.words[59]>.5:
  peer=xyz(_prev.words,56)-xyz(words,56)
  peer_valid=peer.length_squared()<.18*.18
 words.append_array(PackedFloat32Array([peer.x,peer.y,peer.z,1. if peer_valid else 0.]))
 var source=-1 if changed==127 or _after_motion else (1 if _use_raw else 0)
 var taps=1 if preview and economy_motion and reuse!=0 else job.samples
 # An unchanged camera and unchanged shadow slots may probe first.
 # The sign/phase are unused by the reference and still-image paths.
 var policy=0 if job.quality==0 else 1
 if stable_lamps and economy_motion and save and reuse==127 and words[55]<.0:policy=2+(motion_passes&1)
 words.append_array(PackedFloat32Array([taps,mask,2 if preview else (1 if smooth else 0),source,_ages[0],_ages[1],_ages[2],policy,_ages[3],_ages[4],_ages[5],_ages[6]]))
 if words.size()*4!=PARAM_BYTES:
  fault="Bad ray parameter length"
  return
 rd.buffer_update(_params,0,PARAM_BYTES,words.to_byte_array())
 if measure:
  _previous_cost()
  rd.capture_timestamp("Mist.id."+str(job.rev))
  rd.capture_timestamp("Mist.start")
 var cl=rd.raytracing_list_begin()
 rd.raytracing_list_bind_raytracing_pipeline(cl,_pipe)
 rd.raytracing_list_bind_uniform_set(cl,_binding,0)
 rd.raytracing_list_trace_rays(cl,0,_sbt,resolution.x,resolution.y,1)
 rd.raytracing_list_end()
 if smooth:
  if measure:rd.capture_timestamp("Mist.traced")
  resolve(words,1. if preview else (.85 if _after_motion else .53),job,save,reuse)
 _use_raw=smooth
 _after_motion=preview
 if measure:rd.capture_timestamp("Mist.end")
 passes+=1
 for i in 7:
  if (mask&(1<<i))!=0:
   if not preview:_ages[i]+=1
   channel_passes[i]+=1
 if preview:motion_passes+=1
 else:_batch+=1

func release():
 _active=false
 if not rd:return
 if rd.uniform_set_is_valid(_binding):rd.free_rid(_binding)
 if rd.uniform_set_is_valid(_filter_set):rd.free_rid(_filter_set)
 field.texture_rd_rid=RID()
 additional.texture_rd_rid=RID()
 bounce.release()
 pool.release()
 for rid in [_filter_pipe,_filter_shader,_history,_raw_a,_raw_b,extra_texture,texture,_sampler,_params,_sequence,_sbt,_pipe,_shader]:
  if rid:rd.free_rid(rid)
 rd=null

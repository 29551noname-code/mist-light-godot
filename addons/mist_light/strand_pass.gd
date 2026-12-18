# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

extends CompositorEffect
## A per-camera, local temporal resolve. The ray callback runs before the
## velocity attachment exists. This effect consumes it after opaque rendering.
const MAX_W=640
const MAX_H=800
const AREA=MAX_W*MAX_H
var rd:RenderingDevice
var _pipeline=RID()
var _shader=RID()
var _data=RID()
var _sampler=RID()
var _binding=RID()
var _inputs=[]
var _gate=Mutex.new()
var _targets=[]
var _old=[{},{}]
var _live=false
var _stamp=-1
var _page=0
var passes=0
var _diagnose=false
func _init():
 effect_callback_type=EFFECT_CALLBACK_TYPE_POST_OPAQUE
 access_resolved_color=true
 access_resolved_depth=true
 needs_motion_vectors=true
 enabled=false
func prepare(device):
 rd=device
 var src=RDShaderSource.new()
 src.source_compute=FileAccess.get_file_as_string("res://addons/mist_light/strand.comp")
 var spv=rd.shader_compile_spirv_from_source(src)
 if not spv.compile_error_compute.is_empty():
  push_warning("Local motion filter unavailable: "+spv.compile_error_compute)
  return false
 _shader=rd.shader_create_from_spirv(spv)
 if not _shader:return false
 _pipeline=rd.compute_pipeline_create(_shader)
 _sampler=rd.sampler_create(RDSamplerState.new())
 _diagnose="--check" in OS.get_cmdline_user_args() and "--strand-probe" in OS.get_cmdline_user_args()
 _live=_pipeline.is_valid() and _sampler.is_valid()
 return _live
func targets(center,visible,peer,paired,cut):
 _gate.lock()
 _targets=[center if visible else null,peer if paired else null,cut]
 _gate.unlock()
func _resource(t:int,k:int,list:Array):
 var u=RDUniform.new()
 u.uniform_type=t
 u.binding=k
 for r in list:u.add_id(r)
 return u
func _bind(color,depth,motion):
 var next=[color,depth,motion]
 if _inputs==next and rd.uniform_set_is_valid(_binding):return true
 if rd.uniform_set_is_valid(_binding):rd.free_rid(_binding)
 _old=[{},{}]
 if not _data:_data=rd.storage_buffer_create(AREA*4*8)
 if not _data:return false
 _binding=rd.uniform_set_create([
  _resource(RenderingDevice.UNIFORM_TYPE_IMAGE,0,[color]),
  _resource(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,1,[_sampler,depth]),
  _resource(RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,2,[_sampler,motion]),
  _resource(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,3,[_data])],_shader,0)
 _inputs=next
 return _binding.is_valid()
func _render_callback(stage,data):
 if not _live or stage!=EFFECT_CALLBACK_TYPE_POST_OPAQUE:return
 _gate.lock()
 var state=_targets
 _gate.unlock()
 if state.size()!=3 or (state[0]==null and state[1]==null):
  _old=[{},{}]
  return
 var rb=data.get_render_scene_buffers()
 var sc=data.get_render_scene_data()
 if not rb or not sc or rb.get_view_count()!=1:return
 var p:Projection=sc.get_cam_projection()
 if absf(p.z.w+1.)>.0001 or absf(p.x.x)<.01 or absf(p.y.y)<.01:return
 var size:Vector2i=rb.get_internal_size()
 var color=rb.get_color_layer(0)
 var depth=rb.get_depth_layer(0)
 var motion=rb.get_velocity_layer(0)
 if not color or not depth or not motion or not _bind(color,depth,motion):return
 var now=Engine.get_frames_drawn()
 if _stamp<0 or now-_stamp>1 or now<_stamp:_old=[{},{}]
 _stamp=now
 var view:Transform3D=sc.get_cam_transform().affine_inverse()
 var up=view.basis.y
 var jitter=Vector2(p.z.x,p.z.y)
 var near_dist=p.w.z/(1.+p.z.z)
 var far_dist=p.w.z/maxf(.00000001,p.z.z)
 if near_dist<=0. or far_dist<=near_dist:return
 for i in 2:
  var old=_old[i]
  _old[i]={}
  if state[i]==null:continue
  var h=1. if i==0 else .94
  var pos:Vector3=state[i]+Vector3.UP*(1.-h)
  var focus:Vector3=view*pos
  var z=-focus.z
  if z<.4 or z>18.:continue
  # Bound memory and dispatch by projected actor size. During a close-up,
  # keep the crop centred on the portion that is actually on screen.
  var dims=Vector2(size)
  var mid=(Vector2(focus.x*p.x.x,focus.y*p.y.y)/z-jitter+Vector2.ONE)*.5*dims
  var span=absf(p.y.y)*dims.y/maxf(.4,z-.49)
  var rect=Rect2i(Vector2i(mid-Vector2(.40,.61)*span),Vector2i(.8*span+2,1.22*span+2))
  rect=rect.intersection(Rect2i(1,1,size.x-2,size.y-2))
  if rect.size.x<3 or rect.size.y<3:continue
  var extent=rect.size.min(Vector2i(MAX_W,MAX_H))
  rect=Rect2i(rect.position+(rect.size-extent)/2,extent)
  var valid=not old.is_empty() and old.cut==state[2] and old.size==size and old.pos.distance_squared_to(pos)<.18*.18 and absf(old.z-z)<.5 and old.axis.dot(up)>.985 and jitter.distance_to(old.jitter)<.018 and absf(p.x.x-old.focal)<.0005
  var prev:Rect2i=old.rect if valid else rect
  var adjust=.5*(jitter-old.jitter) if valid else Vector2.ZERO
  var base=AREA*(i*2+_page)
  var constants=PackedInt32Array([rect.position.x,rect.position.y,extent.x,extent.y,prev.position.x,prev.position.y,prev.size.x,prev.size.y,base,AREA*(i*2+1-_page),int(valid),0]).to_byte_array()
  constants.append_array(PackedFloat32Array([1./p.x.x,1./p.y.y,jitter.x,jitter.y,up.x,up.y,up.z,near_dist,focus.x,focus.y,focus.z,far_dist,adjust.x,adjust.y,old.z-z if valid else 0.,h]).to_byte_array())
  var cl=rd.compute_list_begin()
  rd.compute_list_bind_compute_pipeline(cl,_pipeline)
  rd.compute_list_bind_uniform_set(cl,_binding,0)
  rd.compute_list_set_push_constant(cl,constants,constants.size())
  rd.compute_list_dispatch(cl,(extent.x+7)/8,(extent.y+7)/8,1)
  if valid:
   rd.compute_list_add_barrier(cl)
   constants.encode_s32(44,1)
   rd.compute_list_set_push_constant(cl,constants,constants.size())
   rd.compute_list_dispatch(cl,(extent.x+7)/8,(extent.y+7)/8,1)
  rd.compute_list_end()
  _old[i]={"cut":state[2],"size":size,"rect":rect,"pos":pos,"z":z,"jitter":jitter,"axis":up,"focal":p.x.x}
  if _diagnose and valid and passes%9==0:
   var marks=rd.buffer_get_data(_data,base*8,extent.x*extent.y*8).to_int32_array()
   var present=0
   var accepted=0
   for j in range(1,marks.size(),22):
    if (marks[j]&0x7fff0000)!=0:
     present+=1
     if marks[j]>0:accepted+=1
   print("STRAND_PROBE ",passes," actor ",i," accepted ",accepted," of ",present," box ",rect," jitter ",adjust)
 passes+=1
 _page=1-_page
func release():
 _live=false
 enabled=false
 if not rd:return
 if rd.uniform_set_is_valid(_binding):rd.free_rid(_binding)
 for r in [_pipeline,_shader,_sampler,_data]:
  if r:rd.free_rid(r)
 rd=null

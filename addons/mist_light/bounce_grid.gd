# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
# Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

extends RefCounted
## World grid + a denser, snapped neighbourhood. One 3D texture for all
## receivers. Each band holds six light lobes and one cell boundary map.
const SIZE=Vector3i(12,7,9)
const PROBES=12*7*9
const PARAM_BYTES=58*16
var atlas=Texture3DRD.new()
var rd:RenderingDevice
var image=RID()
var primary=RID()
var samples=RID()
var params=RID()
var shader=RID()
var pipe=RID()
var sbt=RID()
var sampler=RID()
var integrators=[]
var trace_set=RID()
var last_top=RID()
var ready=false
var fault=""
var updates=0
var relights=0
var near_only=0
var rebuilt=0
var rendered=[]
var sample_cap=0

func binding(index,rid,type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER):
 var u=RDUniform.new()
 u.binding=index
 u.uniform_type=type
 u.add_id(rid)
 return u

func prepare(device):
 rd=device
 var src=RDShaderSource.new()
 src.source_raygen=FileAccess.get_file_as_string("res://addons/mist_light/bounce.rgen")
 var common="#version 460\n#extension GL_EXT_ray_tracing : require\nlayout(location=0) rayPayloadInEXT vec4 result;\n"
 src.source_closest_hit=common+"void main(){result=vec4(gl_HitTEXT,float(gl_InstanceCustomIndexEXT),float(gl_InstanceID),float(gl_PrimitiveID));}"
 src.source_miss=common+"void main(){result=vec4(-1.,0.,0.,0.);}"
 var code=rd.shader_compile_spirv_from_source(src)
 for err in [code.compile_error_raygen,code.compile_error_miss,code.compile_error_closest_hit]:
  if not err.is_empty():fault=err;return false
 shader=rd.shader_create_from_spirv(code)
 if not shader:return false
 var stage=RDPipelineShader.new()
 stage.shader=shader
 var group=RDHitGroup.new()
 group.closest_hit_shader=stage
 pipe=rd.raytracing_pipeline_create([stage],[stage],[group],1)
 if not pipe:return false
 sbt=rd.hit_sbt_create(pipe,1)
 if not sbt:return false
 var slot=rd.hit_sbt_range_alloc(sbt,1)
 if rd.hit_sbt_range_update(sbt,slot,0,PackedInt32Array([0]))!=OK:return false
 var fmt=RDTextureFormat.new()
 fmt.texture_type=RenderingDevice.TEXTURE_TYPE_3D
 fmt.format=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
 fmt.width=SIZE.x
 fmt.height=SIZE.y
 fmt.depth=SIZE.z*14
 fmt.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 image=rd.texture_create(fmt,RDTextureView.new())
 primary=rd.texture_create(fmt,RDTextureView.new())
 if not image or not primary:return false
 rd.texture_clear(image,Color.BLACK,0,1,0,1)
 rd.texture_clear(primary,Color.BLACK,0,1,0,1)
 atlas.texture_rd_rid=image
 params=rd.storage_buffer_create(PARAM_BYTES)
 var filter=RDSamplerState.new()
 filter.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
 filter.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
 sampler=rd.sampler_create(filter)
 if not params or not sampler:return false
 # Compile once per quality-independent integration stage. Separate
 # resources give the render graph a real write -> read dependency.
 var kernel=FileAccess.get_file_as_string("res://addons/mist_light/integrate.comp")
 for second in [false,true]:
  var reduce=RDShaderSource.new()
  reduce.source_compute=kernel.replace("#version 460","#version 460\n#define SECONDARY") if second else kernel
  var compiled=rd.shader_compile_spirv_from_source(reduce)
  if not compiled.compile_error_compute.is_empty():
   fault=compiled.compile_error_compute
   return false
  var module=rd.shader_create_from_spirv(compiled)
  if not module:return false
  var pipeline=rd.compute_pipeline_create(module)
  integrators.append([module,pipeline,RID()])
  if not pipeline:return false
 ready=true
 return true

func _free_sets():
 if trace_set and rd.uniform_set_is_valid(trace_set):rd.free_rid(trace_set)
 trace_set=RID()
 for stage in integrators:
  if stage[2] and rd.uniform_set_is_valid(stage[2]):rd.free_rid(stage[2])
  stage[2]=RID()

func _reserve(count):
 if sample_cap>=count:return true
 _free_sets()
 if samples:rd.free_rid(samples)
 rendered=[]
 sample_cap=0
 samples=rd.storage_buffer_create(2*PROBES*count*32)
 if not samples:return false
 for i in 2:
  var bindings=[binding(0,samples),binding(1,primary if i==0 else image,RenderingDevice.UNIFORM_TYPE_IMAGE)]
  if i==1:
   var input_tex=binding(2,sampler,RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE)
   input_tex.add_id(primary)
   bindings.append(input_tex)
   bindings.append(binding(3,params))
  integrators[i][2]=rd.uniform_set_create(bindings,integrators[i][0],0)
  if not integrators[i][2]:return false
 sample_cap=count
 return true

func update(top,bytes:PackedByteArray,count,geometry):
 if not ready or bytes.size()!=PARAM_BYTES or count not in [64,128,256]:
  fault="Bad bounce input"
  return false
 if not _reserve(count):
  fault="Invalid probe buffers"
  return false
 if top!=last_top or not trace_set or not rd.uniform_set_is_valid(trace_set):
  if trace_set and rd.uniform_set_is_valid(trace_set):rd.free_rid(trace_set)
  trace_set=rd.uniform_set_create([binding(0,top,RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE),binding(1,params),binding(2,samples)],shader,0)
  if not trace_set:fault="Bounce bindings unavailable";return false
  last_top=top
 # Compare to the most recently *rendered* packet. Scene sync may replace
 # pending packets before a render. Never reuse geometry across a mask,
 # material, proxy, direction count or volume change.
 var shape=[geometry,count,bytes.slice(0,32),bytes.slice(14*16,30*16),bytes.decode_float(56*16+4)]
 var close_grid=bytes.slice(30*16,32*16)
 var lights=[bytes.slice(32,14*16),bytes.slice(32*16,57*16)]
 var full=rendered.is_empty() or rendered[0]!=shape
 var moved=full or rendered[1]!=close_grid
 var local_only=not full and moved and lights==rendered[2]
 var first=1 if local_only else 0
 var bands=2-first
 var flags=3 if full else (2 if moved else 0)
 var packet=bytes.duplicate()
 packet.encode_float(57*16,first)
 packet.encode_float(57*16+4,flags)
 rd.buffer_update(params,0,PARAM_BYTES,packet)
 var cl=rd.raytracing_list_begin()
 rd.raytracing_list_bind_raytracing_pipeline(cl,pipe)
 rd.raytracing_list_bind_uniform_set(cl,trace_set,0)
 rd.raytracing_list_trace_rays(cl,0,sbt,count,PROBES*bands,1)
 rd.raytracing_list_end()
 var pack=PackedInt32Array([count,SIZE.x,SIZE.y,SIZE.z,first,0,0,0]).to_byte_array()
 for stage in integrators:
  var comp=rd.compute_list_begin()
  rd.compute_list_bind_compute_pipeline(comp,stage[1])
  rd.compute_list_bind_uniform_set(comp,stage[2],0)
  rd.compute_list_set_push_constant(comp,pack,32)
  rd.compute_list_dispatch(comp,PROBES*bands,1,1)
  rd.compute_list_end()
 rendered=[shape,close_grid,lights]
 if local_only:near_only+=1
 if flags==0:relights+=1
 if full:rebuilt+=1
 updates+=1
 return true

func release():
 if not rd:return
 ready=false
 atlas.texture_rd_rid=RID()
 _free_sets()
 for stage in integrators:
  if stage[1]:rd.free_rid(stage[1])
  if stage[0]:rd.free_rid(stage[0])
 integrators.clear()
 for r in [samples,params,sampler,primary,image,sbt,pipe,shader]:
  if r:rd.free_rid(r)
 rd=null

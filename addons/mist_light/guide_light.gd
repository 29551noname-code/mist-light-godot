# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

extends Node3D
## A reserved, shadow-casting OmniLight3D. A game can supply its own illumination
## scalar to advance(), or sample only external lights with measure() during physics.
enum Policy { AUTO, OFF, ON }
var policy=Policy.AUTO
var offset=Vector3(.46,1.53,.54)
var target:Node3D
var light=OmniLight3D.new()
var power=.84
var on_below=.075
var off_above=.19
var fade_in=.36
var fade_out=.50
var darkness_delay=.16
var light_delay=.25
var follow_time=.085
var collision_mask=1
var wanted=false
var brightness=.0
var incident=.0
var _timer=.0
var _located=false
var _last_policy=-1

func setup(focus:Node3D):
 target=focus
 light.name="GuideLight"
 light.light_color=Color("ffdda5")
 light.light_size=.056
 light.omni_range=4.25
 light.omni_attenuation=1.38
 light.light_energy=0.
 light.shadow_enabled=true
 light.shadow_bias=.025
 light.shadow_normal_bias=.35
 add_child(light)
 follow(0.,true)

func follow(delta,snap=false):
 if not is_instance_valid(target):return
 var basis=target.global_basis.orthonormalized()
 var dest=target.global_position+basis*offset
 if not _located or snap or dest.distance_squared_to(global_position)>6.25:
  global_position=dest
  _located=true
 else:
  global_position=global_position.lerp(dest,1.-exp(-delta/maxf(follow_time,.001)))
  if global_position.distance_squared_to(dest)<.0000005:global_position=dest

func advance(delta,external_light,snap=false):
 follow(delta,snap)
 incident=maxf(0.,external_light)
 var next=wanted
 if policy==Policy.ON:next=true
 elif policy==Policy.OFF:next=false
 elif incident<on_below:next=true
 elif incident>off_above:next=false
 if _last_policy!=policy:
  _last_policy=policy
  _timer=.0
 if next!=wanted:
  _timer+=delta
  if snap or policy!=Policy.AUTO or _timer>=(darkness_delay if next else light_delay):
   wanted=next
   _timer=.0
 else:_timer=.0
 var dest=1. if wanted else .0
 brightness=dest if snap else move_toward(brightness,dest,delta/maxf(.001,fade_in if wanted else fade_out))
 light.light_energy=power*smoothstep(.0,1.,brightness)
 visible=brightness>.0001

func _clear(space,p,q,excluded):
 var ray=PhysicsRayQueryParameters3D.create(p,q,collision_mask,excluded)
 ray.hit_from_inside=true
 return space.intersect_ray(ray).is_empty()

## Approximate brightness at the upper body, not lux. Supply the collision
## layers of walls and roofs. Never sample the guide's own light or exposure.
func measure(environment:Environment,sources:Array):
 if not is_instance_valid(target):return 1.
 var total=.0
 if environment and environment.ambient_light_source==Environment.AMBIENT_SOURCE_COLOR:
  total=environment.ambient_light_energy*environment.ambient_light_color.srgb_to_linear().get_luminance()
 var space=target.get_world_3d().direct_space_state
 var excluded:Array[RID]=[]
 if target is CollisionObject3D:excluded.append(target.get_rid())
 var origin=target.global_position
 var across=target.global_basis.x.normalized()*.155
 var points=[origin+Vector3.UP*1.59,origin+Vector3.UP*1.28+across,origin+Vector3.UP*1.28-across]
 for source in sources:
  if not is_instance_valid(source) or source==light or not source.is_visible_in_tree() or source.light_energy<=.0001:continue
  var strength=source.light_energy*source.light_color.srgb_to_linear().get_luminance()/float(points.size())
  for p in points:
   if source is DirectionalLight3D:
    if _clear(space,p,p+source.global_basis.z.normalized()*40.,excluded):total+=strength
   elif source is OmniLight3D:
    var d=p.distance_to(source.global_position)
    if d>=source.omni_range:continue
    if _clear(space,p,source.global_position,excluded):
     total+=strength*pow(1.-pow(d/source.omni_range,4.),2.)/pow(maxf(.2,d),source.omni_attenuation)
 return total

// SPDX-FileCopyrightText: 2026 29551noname-code
// SPDX-License-Identifier: MIT AND PolyForm-Noncommercial-1.0.0
// Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot
// Earlier Aster code: MIT. New work: PolyForm Noncommercial 1.0.0. See NOTICE.md.

// Shared light transport. Use once in fragment(), then consult it per light.
// The native distance/cone attenuation is retained for local lights.
uniform sampler2D ml_field : hint_default_white,filter_linear,repeat_disable;
uniform bool ml_rt=false;
uniform bool ml_has_sun=false;
uniform sampler2D ml_additional : hint_default_white,filter_linear,repeat_disable;
uniform vec4 ml_points[5];
uniform vec3 ml_sun=vec3(0.,1.,0.);
uniform vec3 ml_lamp=vec3(0.);

uniform sampler3D ml_room : filter_linear,repeat_disable;
uniform float ml_indirect=0.;
uniform vec3 ml_min;
uniform vec3 ml_inverse_span;
uniform vec3 ml_near_min;
uniform vec3 ml_near_extent;
vec3 ml_probe_read(vec3 coord,vec3 normal,int layer){
 vec3 dims=vec3(12.0,7.0,9.0);
 vec3 pos=clamp(coord,vec3(0.),vec3(1.))*(dims-1.);
 vec3 cell=min(floor(pos),dims-2.0);
 // Cut interpolation where the three visibility segments hit geometry.
 vec3 limit=texelFetch(ml_room,ivec3(cell)+ivec3(0,0,9*(layer+6)),0).rgb;
 vec3 fraction=pos-cell;
 vec3 barrier=smoothstep(limit-.012,limit+.012,fraction);
 vec3 split=step(limit,vec3(0.997));
 pos=cell+mix(fraction,barrier,split);
 vec3 at=(pos+.5)/dims;
 vec3 w=normal*normal;
 vec3 slices=(float(layer)+at.z+vec3(0.0,2.0,4.0)+step(normal,vec3(0.0)))/14.0;
 vec3 irradiance=textureLod(ml_room,vec3(at.xy,slices.x),0.).rgb*w.x;
 irradiance+=textureLod(ml_room,vec3(at.xy,slices.y),0.).rgb*w.y;
 irradiance+=textureLod(ml_room,vec3(at.xy,slices.z),0.0).rgb*w.z;
 return irradiance;
}
vec3 ml_bounce(vec3 mlb_view_p,vec3 mlb_view_n,mat4 mlb_inv_view,vec3 mlb_albedo,float mlb_ao){
 if(ml_indirect<=0. || !ml_rt)return vec3(0.);
 vec3 mlb_n=normalize(mat3(mlb_inv_view)*mlb_view_n);
 vec3 mlb_p=(mlb_inv_view*vec4(mlb_view_p,1.)).xyz+mlb_n*.045;
 vec3 mlb_u=(mlb_p-ml_min)*ml_inverse_span;
 vec3 mlb_outside=max(vec3(0.),max(-mlb_u,mlb_u-1.));
 float mlb_fade=1.-smoothstep(.012,.16,max(max(mlb_outside.x,mlb_outside.y),mlb_outside.z));
 if(mlb_fade<=0.)return vec3(0.);
 vec3 rel=(mlb_p-ml_near_min)*ml_near_extent;
 // Retain the dense solution at room bounds, including the floor.
 vec3 low=step(abs((ml_near_min-ml_min)*ml_inverse_span),vec3(.00001));
 vec3 high=step(abs((ml_near_min-ml_min+1./ml_near_extent)*ml_inverse_span-1.),vec3(.00001));
 vec3 border=min(rel+low,1.0-rel+high);
 // Blend the grids only along their internal transition band.
 float fine=smoothstep(0.015,0.21,min(border.x,min(border.y,border.z)));
 vec3 energy=vec3(0.);
 if(fine<1.)energy=ml_probe_read(mlb_u,mlb_n,0)*(1.-fine);
 if(fine>0.0)energy+=ml_probe_read(rel,mlb_n,7)*fine;
 return energy*mlb_albedo*(ml_indirect*mlb_fade*mlb_ao);
}
varying vec4 ml_sample;
varying vec4 ml_locals;
vec4 ml_read_points(vec2 uv){
 if(!ml_rt)return vec4(1.);
 return textureLod(ml_additional,uv,0.);
}
varying vec3 ml_position;
vec4 ml_read(vec2 uv){
 if(!ml_rt)return vec4(1.);
 return textureLod(ml_field,uv,0.);
}
bool ml_primary(bool directional,vec3 direction,mat4 inv_view){
 return directional && ml_has_sun && dot((inv_view*vec4(direction,0.)).xyz,ml_sun)>.9999;
}
float ml_shadow(bool primary,bool directional,vec3 view_p,vec3 direction,mat4 view,float attenuation,bool skin){
 if(!ml_rt)return attenuation;
 if(primary)return skin?ml_sample.g:ml_sample.r;
 if(!directional){
  // Godot calls light() per light. Pick the closest matching view-space ray.
  // Skip inactive slots, emitters outside range and unrelated native lights.
  float best=0.000004;
  float visibility=1.;
  for(int i=0;i<5;++i){
   vec4 bulb=ml_points[i];
   if(bulb.w<=0.)continue;
   vec3 to_lamp=(view*vec4(bulb.xyz,1.)).xyz-view_p;
   float d2=dot(to_lamp,to_lamp);
   if(d2>bulb.w*bulb.w||d2<1e-10)continue;
   vec3 error=to_lamp*inversesqrt(d2)-direction;
   float delta=dot(error,error);
   if(delta<best){
    best=delta;
    visibility=i==0?ml_sample.b:ml_locals[max(0,i-1)];
   }
  }
  return attenuation*visibility;
 }
 return attenuation;
}

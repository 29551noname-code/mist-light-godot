// SPDX-FileCopyrightText: 2026 29551noname-code
// SPDX-License-Identifier: MIT
// Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

// Per-fragment light directions are shared by the clustered local lights.
// Out-of-range slots use a sentinel outside the unit sphere.
varying vec3 match0;
varying vec3 match1;
varying vec3 match2;
varying vec3 match3;
varying vec3 match4;
vec3 emitter_dir(vec4 bulb, mat4 view, vec3 pos) {
 vec3 v=(view*vec4(bulb.xyz,1.)).xyz-pos;
 float d=dot(v,v);
 return (d<=bulb.w*bulb.w && d>=1e-10 && bulb.w>0.)?v*inversesqrt(d):vec3(4.);
}
float shadow_for_receiver(bool primary,bool directional,vec3 direction,float attenuation,bool skin){
 if(!ml_rt)return attenuation;
 if(directional)return primary?(skin?ml_sample.g:ml_sample.r):attenuation;
 float best=.000004;
 float vis=1.;
 vec3 e=match0-direction;
 float d=dot(e,e);
 if(d<best){best=d;vis=ml_sample.b;}
 e=match1-direction;
 d=dot(e,e);
 if(d<best){best=d;vis=ml_locals.x;}
 e=match2-direction;
 d=dot(e,e);
 if(d<best){best=d;vis=ml_locals.y;}
 e=match3-direction;
 d=dot(e,e);
 if(d<best){best=d;vis=ml_locals.z;}
 e=match4-direction;
 d=dot(e,e);
 if(d<best){vis=ml_locals.w;}
 return attenuation*vis;
}

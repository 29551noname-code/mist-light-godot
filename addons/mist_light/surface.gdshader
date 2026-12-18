// SPDX-FileCopyrightText: 2026 29551noname-code
// SPDX-License-Identifier: MIT
// Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

shader_type spatial;
render_mode cull_disabled;
#include "res://addons/mist_light/lighting.gdshaderinc"
uniform vec3 base_color:source_color=vec3(.72);
uniform sampler2D base_map:source_color,hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float gloss:hint_range(0.,1.)=.12;
uniform float ambient_occlusion:hint_range(0.,1.)=.88;
uniform float metal:hint_range(0.,1.)=.0;
void fragment(){
 ml_position=VERTEX;
 ml_sample=ml_read(SCREEN_UV);
 ml_locals=ml_read_points(SCREEN_UV);
 ALBEDO=texture(base_map,UV).rgb*base_color;
 METALLIC=metal;
 ROUGHNESS=1.-gloss;
 AO=mix(1.,ml_sample.a,ambient_occlusion);
 AO_LIGHT_AFFECT=.18;
 EMISSION=ml_bounce(VERTEX,NORMAL,INV_VIEW_MATRIX,ALBEDO*(1.-metal),ml_sample.a);
}
void light(){
 bool primary=ml_primary(LIGHT_IS_DIRECTIONAL,LIGHT,INV_VIEW_MATRIX);
 float a=ml_shadow(primary,LIGHT_IS_DIRECTIONAL,ml_position,LIGHT,VIEW_MATRIX,ATTENUATION,false);
 vec3 radiance=LIGHT_COLOR*a/PI;
 float d=max(.0,dot(NORMAL,LIGHT));
 DIFFUSE_LIGHT+=radiance*d*(1.-metal);
 float h=max(.0,dot(normalize(VIEW+LIGHT),NORMAL));
 float shininess=mix(12.,120.,gloss*gloss);
 SPECULAR_LIGHT+=radiance*pow(h,shininess)*gloss*d*mix(vec3(.18),ALBEDO*3.,metal);
}

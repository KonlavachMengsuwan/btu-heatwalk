shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, skip_vertex_transform;
#include "res://wide.gdshaderinc"
uniform sampler2D top_mask : filter_nearest,repeat_disable;
varying vec2 canopy_uv;
varying vec2 mask_info;
uniform bool thermal=false;
uniform bool lit=true;
uniform sampler2D crown_normals : filter_nearest, repeat_disable;
uniform sampler2D crown_photo : filter_linear_mipmap,repeat_disable;
varying vec3 crown_dir;
varying float exposure;
varying float light_path;
varying float skyward;
uniform sampler2D native_rgb : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 affine_x;
uniform vec2 affine_z;
uniform vec2 affine_origin;
varying float depth;
varying vec3 botany;
varying vec2 turn;
varying float phase;
varying vec2 above;
void vertex(){
 vec3 centre = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz;
 depth=length(centre);
 botany=INSTANCE_CUSTOM.xyz;
 exposure=INSTANCE_CUSTOM.w;
 bool more=botany.z<0.;
 botany.z=abs(botany.z);
 int point_index=INSTANCE_ID+(more ? 381675 : 0);
 vec4 lighting=texelFetch(crown_normals,ivec2(point_index%1024,point_index/1024),0);
 crown_dir=lighting.rgb*2.-1.;
 light_path=lighting.a;
 skyward=dot(normalize(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz),normalize(vec3(.41253,1.,.77701)));
 phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(13.45,87.33)))*382.1);
 turn=vec2(cos(phase*6.283),sin(phase*6.283));
 canopy_uv=wide_uv(MODEL_MATRIX[3].xz);
 mask_info=more ? vec2(0.,.56) : texelFetch(top_mask,ivec2(INSTANCE_ID%1024,INSTANCE_ID/1024),0).rg;
 above=affine_origin+affine_x*MODEL_MATRIX[3].x+affine_z*MODEL_MATRIX[3].z;
 vec2 radius=vec2(botany.x);
 if(botany.y>.5)radius*=vec2(1.24,1.08);
 if(lit && !thermal && botany.y>.5){
  radius*=vec2(.98+.14*phase,.87+.19*phase);
 }
 VERTEX = centre+vec3(VERTEX.xy*radius,0.);
}
void fragment(){
 if(mask_info.r>.5)discard;
 vec2 side=2.*(UV-vec2(.5));
 vec2 q=vec2(dot(side,turn),dot(side,vec2(-turn.y,turn.x)));
 float r=dot(q,q);
 if(r>1.) discard;
 vec3 tint=COLOR.rgb;
 if(botany.y>.5){
  // Airborne RGB contributes fine contrast only within the image and only on green canopy.
  // Laser position, colour and footprint stay independent of this visual enhancement.
  float texture_detail=0.;
  float texture_cut=0.;
  if(max(abs(above.x-.5),abs(above.y-.5))<.488){
   vec2 lookup=above+(affine_x*q.x+affine_z*q.y)*botany.x*.61;
   vec3 crown=textureLod(crown_photo,lookup,clamp(log2(max(.05,depth*.023)),0.,2.2)).rgb;
   float coverage=textureLod(crown_photo,above,2.).b;
   texture_detail=clamp((crown.x-.5)*.98+(crown.y-.5)*.49,-.40,.41)*coverage;
   texture_cut=texture_detail+.6*coverage*(crown.y-.5);
  }
  float m=sin(12.4*q.x+3.1*q.y+phase*6.0)+cos(7.5*q.x-11.9*q.y);
  float tips=sin(q.x*24.+q.y*8.+phase)*cos(q.y*32.-q.x*7.);
  float small=cos(17.2*q.x+14.2*q.y+phase)*sin(11.9*q.y-18.7*q.x);
  float silhouette=.62+.115*m+.18*small+.13*tips+texture_cut*.96;
  if(lit && !thermal){
   // Fade the finest leaf edges once the entire patch occupies a few pixels.
   float span=botany.x*520./max(depth,.4);
   float close=smoothstep(3.,11.,span);
   vec2 axis=vec2(q.x*34.+q.y*7.7,q.y*27.+q.x*9.5)+vec2(phase*47.,phase*21.);
   float serrated=sin(axis.x)*cos(axis.y)*sin(axis.y*.725-axis.x*.32);
   silhouette+=.28*serrated*close+.05*tips;
   if(close>.47 && r>.11 && serrated<-.635)discard;
  }
  if(r>silhouette || (r>.17 && m+small< -1.96))discard;
  float light=botany.z*(1.025+.055*m+.095*small-.11*side.y-.11*r+texture_detail);
  if(lit && !thermal){
   float sunward=dot(crown_dir,normalize(vec3(.4125,1.,.7770)));
   float radiance=smoothstep(.045,.97,.60*light_path+.16*exposure+.26*sunward+.09-.135*side.y+.04*tips);
   vec3 shade=mix(vec3(.555,.705,.79),vec3(1.30,1.26,1.06),radiance);
   float lum=dot(tint,vec3(.21,.72,.07));
   tint=mix(vec3(lum),tint,1.07);
   tint*=shade*light*(1.+.055*tips);
   tint+=vec3(.065,.078,.024)*radiance*smoothstep(.46,1.,r);
   if(mask_info.y>.05 && max(abs(canopy_uv.x-.5),abs(canopy_uv.y-.5))<.493){
    vec2 sample_uv=canopy_uv+(wide_x*q.x+wide_z*q.y)*botany.x*.51;
    vec3 aerial=textureLod(wide_rgb,sample_uv,clamp(log2(max(.02,depth*.022)),0.,2.3)).rgb;
    float foliage=smoothstep(.02,.095,aerial.g-aerial.b);
    vec3 broad=textureLod(wide_rgb,canopy_uv,3.8).rgb;
    vec3 patch=mix(aerial,aerial+clamp(aerial-broad,vec3(-.085),vec3(.085)),.69);
    tint=mix(tint,patch*vec3(1.10,1.07,1.0),foliage*mask_info.y*(overhead?.75:.28));
    tint*=1.+clamp(dot(aerial-broad,vec3(.21,.72,.07))*1.6,-.19,.25)*foliage;
   }
   float rim=smoothstep(.12,.98,r);
   float transmission=pow(max(0.,-skyward),3.)*light_path;
   tint+=vec3(.115,.145,.036)*transmission*(.31+.69*rim);
   tint*=mix(.945,1.065,light_path);
   tint=mix(tint,tint/(1.+.38*max(vec3(0.),tint-.60)),.85);
  } else {tint*=light;}
 } else { tint*=1.02-.09*r; }
 if(lit && !thermal && botany.y<.5)tint*=mix(vec3(.70,.77,.84),vec3(1.09,1.06,1.02),light_path);
 if(thermal)tint=vec3(.105,.142,.18)+vec3(dot(tint,vec3(.04,.10,.04)));
 float haze=overhead ? smoothstep(48.,108.,depth)*.1 : smoothstep(18.,82.,depth)*.55;
 if(lit && !thermal && !overhead)haze=.36*smoothstep(26.,112.,depth);
 ALBEDO=mix(tint,vec3(.79,.86,.89),haze);
}



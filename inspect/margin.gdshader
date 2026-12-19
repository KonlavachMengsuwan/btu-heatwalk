shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://wide.gdshaderinc"
uniform sampler2D outer_laser : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D outer_mask : filter_linear_mipmap,repeat_disable;
uniform bool thermal=false;
uniform sampler2D ext_support : filter_nearest,repeat_disable;
uniform sampler2D masonry : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D north_env : source_color, filter_linear_mipmap,repeat_disable;
uniform sampler2D east_env : source_color, filter_linear_mipmap,repeat_disable;
varying vec3 pos;
varying float distance_m;
#include "res://ground_rgb.gdshaderinc"
void vertex(){
 pos=VERTEX;
 distance_m=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
// Eight in-game campus colour/depth probes in the shared coordinate frame.
// Adjacent views provide approximate parallax, independent of all thermal data.
vec3 lens(bool east,float i){
 if(east){
  if(i<.5)return vec3(53.,4.,6.);
  if(i<1.5)return vec3(50.5,4.,16.);
  if(i<2.5)return vec3(49.5,4.,26.);
  return vec3(49.5,4.,36.);
 }
 return vec3(-8.+10.*i,4.,-7.+2.*i+(i>2.5?.2:0.));
}
vec2 project_local(vec3 hit){
 return vec2(.5)+vec2(.26227,-.46626)*hit.xy/max(.25,hit.z);
}
vec4 read_environment(bool east,vec2 cell0,vec2 q,float blur){
 vec2 st=(cell0+clamp(q,vec2(.018),vec2(.982)))*.5;
 return east ? textureLod(east_env,st,blur) : textureLod(north_env,st,blur);
}
vec4 scene_sample(bool east,float idx,vec3 point,vec3 outgoing,float softness){
 vec3 rel=point-lens(east,idx);
 vec3 shift=east ? vec3(-rel.z,rel.y,-rel.x) : vec3(-rel.x,rel.y,rel.z);
 vec3 dir=east ? vec3(-outgoing.z,outgoing.y,-outgoing.x) : vec3(-outgoing.x,outgoing.y,outgoing.z);
 vec2 corner=vec2(mod(idx,2.),floor(.5*idx));
 float facing=smoothstep(.11,.60,dir.z);
 vec3 v=dir/max(dir.z,.16);
 float range0=outgoing.y>.08 ? 75. : 34.;
 vec2 st=project_local(shift+v*(range0-shift.z));
 float depth0=read_environment(east,corner,st,3.8).a*128.;
 float distance0=clamp(depth0,13.,96.);
 vec2 adjusted=project_local(shift+v*(distance0-shift.z));
 st+=clamp(adjusted-st,vec2(-.06),vec2(.06))*.73;
 vec4 result=read_environment(east,corner,st,softness);
 float weight=1.-smoothstep(.295,.480,max(abs(st.x-.5),abs(st.y-.5)));
 return vec4(result.rgb,weight*facing);
}
vec3 bounce_light(vec3 base, vec3 point, vec3 ray, float row, float confidence, vec2 relief){
 bool east=row>4.5;
 float a=(point.z-21.5)/21.;
 float slope=(.97515*a*a*a-1.3314*a*a+9.4668*a-3.843)/21.;
 vec3 normal=east ? normalize(vec3(-1.,-.08,slope)) : normalize(vec3(-.21,0.,.978));
 vec3 across=east ? normalize(vec3(slope,0.,1.)) : normalize(vec3(.978,0.,.21));
 normal=normalize(normal+across*relief.x*.018+vec3(0.,-.018*relief.y,0.));
 vec3 outgoing=reflect(ray,normal);
 float index0=clamp(east ? (point.z-6.)*.1 : (point.x+8.)*.1,0.,2.999);
 float lo=floor(index0);
 float softness=east ? 1.85 : 2.84;
 vec4 c0=scene_sample(east,lo,point,outgoing,softness);
 vec4 c1=scene_sample(east,lo+1.,point,outgoing,softness);
 vec4 sample0=mix(c0,c1,smoothstep(.06,.94,index0-lo));
 float above=smoothstep(0.,15.,point.y);
 float f=pow(1.-clamp(-dot(normal,ray),0.,1.),4.);
 float sky=smoothstep(-.075,.18,outgoing.y);
 float horizon=exp(-abs(outgoing.y-.014)*12.);
 vec3 skycolour=mix(vec3(.11,.155,.171),vec3(.31,.47,.585),sky)+vec3(.193,.185,.146)*horizon;
 vec3 neutral=mix(vec3(.105,.142,.159),vec3(.35,.425,.497),pow(above,.5));
 vec3 ambient=mix(neutral,base,.23+.24*confidence);
 if(east){
  ambient=mix(vec3(.18,.244,.269),vec3(.46,.555,.603),smoothstep(.0,13.,point.y))*.58+base*.42;
  ambient*=.88+.20*smoothstep(-.39,.35,slope);
 }
 float visibility=smoothstep(.06,.90,confidence);
 vec3 diffuse=mix(ambient,skycolour,(east?.265:.195)+.23*f);
 float strength=east ? .365 : .205;
 if(row>5.5)strength=.055;
 float influence=visibility*(strength+.18*f)*sample0.a;
 return mix(diffuse,sample0.rgb*vec3(.86,.95,1.005),influence);
}
void fragment(){
 vec3 tint=COLOR.rgb;
 bool added=UV.x< -19.5;
 bool exterior=added || (UV.x<-.5 && UV.x>-1.5);
 if(exterior){
  if(pos.x>=0.0 && pos.x<=40.0 && pos.z>=0.0 && pos.z<=40.0)discard;
  vec2 walk_uv=(pos.xz+vec2(127.4,153.4))/241.;
  bool ext=all(greaterThanEqual(walk_uv,vec2(0.))) && all(lessThan(walk_uv,vec2(1.))) && texture(ext_support,walk_uv).r>.5;
  if(added!=ext)discard;
  if(!thermal && (detailed || added)){
   vec3 near_rgb=survey_rgb(pos.xz,COLOR.rgb);
   float outer=smoothstep(28.,38.,max(abs(pos.x-20.),abs(pos.z-20.)));
   vec2 st=walk_uv;
   vec3 ok=texture(outer_mask,st).rgb;
   vec3 far_base=mix(vec3(.244,.281,.292),texture(outer_laser,st).rgb,ok.g);
   vec3 far_rgb=mix(far_base,texture(wide_rgb,wide_uv(pos.xz)).rgb,ok.r);
   if(lit && detailed){
    vec2 cp=wide_uv(pos.xz);
    vec3 smooth_rgb=textureLod(wide_rgb,cp,2.1).rgb;
    float near=1.-smoothstep(6.0,19.0,distance_m);
    // Local photos supply high-frequency variation, with no tiled material overlays.
    vec2 dx=dFdx(cp)*.72;
    vec2 dy=dFdy(cp)*.72;
    vec3 aerial=textureGrad(wide_rgb,cp,dx,dy).rgb;
    vec2 texel=1./vec2(textureSize(wide_rgb,0));
    vec3 grad=textureGrad(wide_rgb,cp+texel*vec2(.6,1.),dx,dy).rgb-textureGrad(wide_rgb,cp-texel*vec2(.6,1.),dx,dy).rgb;
    float contrast=dot(grad,vec3(.21,.72,.07));
    vec3 grain=clamp((aerial-smooth_rgb)*.94,vec3(-.087),vec3(.087));
    far_rgb=mix(far_rgb,aerial+grain+clamp(contrast*.53,-.06,.06),near*ok.r);
    far_rgb*=.94+.07*ok.b;
   }
   tint=mix(near_rgb,far_rgb,outer);
   if(lit && detailed)tint=sunlit_ground(tint,pos.xz,CAMERA_POSITION_WORLD.xz);
  }
 } else if(UV.x>=0.0) {
  vec4 samples=texture(atlas,UV);
  float occlusion=0.63+0.37*smoothstep(-.15,2.1,pos.y);
  tint=samples.rgb*occlusion;
  if(lit && detailed && !thermal){
   float row=floor(UV.y*7.);
   // Retain narrow measured colour changes along each elevation.
   vec2 dy=vec2(0.,1.0/float(textureSize(atlas,0).y));
   vec3 mid=.5*(texture(atlas,UV+dy*5.0).rgb+texture(atlas,UV-dy*5.0).rgb);
   tint+=clamp(samples.rgb-mid,vec3(-.055),vec3(.055))*samples.a;
   vec4 measured=texture(masonry,UV);
   vec2 tilt=(textureLod(masonry,UV,2.4).rg-.5)*measured.a;
   float local=(measured.b-.5)*measured.a*samples.a;
   if(row<.5 || row>4.5){
    vec3 incoming=normalize(pos-CAMERA_POSITION_WORLD);
    float broad=textureLod(atlas,UV,4.25).a;
    float support=row<.5 ? smoothstep(.02,.745,broad)*smoothstep(.02,.40,samples.a) : samples.a;
    tint=bounce_light(mix(tint,textureLod(atlas,UV,3.25).rgb,.45),pos,incoming,row,support,tilt);
    tint+=clamp(local*.145,-.04,.04)*vec3(.92,.98,1.);
   } else {
    tint*=vec3(1.015,1.028,1.03);
    tint+=clamp(local*.61,-.123,.123);
    tint*=1.+clamp(.19*tilt.x-.29*tilt.y,-.11,.11);
   }
   tint*=.75+.25*smoothstep(-.15,1.77,pos.y);
   if(row<.5){
    // Local contact at recorded ledge bands. Keep unobserved areas neutral.
    float tier=min(abs(pos.y-4.825),abs(pos.y-8.375));
    float glow=1.-smoothstep(.02,.075,tier);
    float overhang=1.-smoothstep(.06,.245,tier);
    float local_support=smoothstep(.045,.6,textureLod(atlas,UV,3.8).a)*smoothstep(.015,.36,samples.a);
    tint*=1.+local_support*(.78*glow-.38*overhang);
    float band=pos.y<6.45?4.825:8.375;
    float below=(1.-smoothstep(.0,.54,band-pos.y))*smoothstep(.0,.06,band-pos.y);
    tint*=1.-below*.29*local_support;
    tint*=.85+.15*smoothstep(0.,.39,16.12-pos.y);
   }
   if(row>4.5 && row<5.5){
    tint*=mix(vec3(.79,.85,.89),vec3(1.0),smoothstep(.02,.58,12.58-pos.y));
    tint=mix(vec3(.285,.33,.352),tint,smoothstep(.22,1.08,pos.y));
   }
  }
 } else if(UV.x>-2.5) {
  tint+=vec3(.1)*smoothstep(0.,13.,pos.y);
  if(lit && detailed && !thermal){
   float edge=clamp(dot(normalize(pos-CAMERA_POSITION_WORLD),vec3(-.21,0.,.978)),0.,1.);
   tint*=vec3(.96,1.04,1.11)*(.59+.74*smoothstep(0.,11.,pos.y))*(1.+.3*(1.-edge));
   tint*=.73+.27*smoothstep(.0,.42,11.86-pos.y);
  }
 } else if(UV.x< -9.5){
  // Neutral, untextured gap mask. Keep the end of the measured wall distinguishable.
  tint=mix(vec3(.155,.18,.205),vec3(.269,.303,.326),smoothstep(-.05,.46,pos.y));
 } else if(UV.x< -5.5){
  if(UV.x> -6.5 && pos.y>12.1 && pos.x>42.0) {
   tint=mix(tint,vec3(.66,.723,.78),.54);
  }
  if(lit && detailed && !thermal){
   vec3 n=normalize(cross(dFdx(pos),dFdy(pos)));
   if(dot(n,CAMERA_POSITION_WORLD-pos)<0.)n=-n;
   float lambert=max(0.,dot(n,normalize(vec3(.4125,1.,.7770))));
   if (pos.y>12.1 && pos.x>42.0) tint*=.95+.10*lambert;
   else tint*=mix(vec3(.63,.72,.8),vec3(1.34,1.27,1.14),lambert);
   tint*=.68+.32*smoothstep(.0,.25,pos.y);
  }
 } else if(UV.x< -4.5){
  tint*=1.23;
 }
 if(thermal)tint=vec3(.10,.137,.177)+vec3(dot(tint,vec3(.04,.09,.04)));
 if(thermal && exterior){
  // Spatially fixed hatch only on unobserved ground. No thermal sample here.
  float coord=dot(pos.xz,vec2(.73,.73));
  float width=max(.003,fwidth(coord));
  float hatch=1.-smoothstep(.067,.067+width,abs(fract(coord)-.5));
  tint=mix(vec3(.133,.178,.217),vec3(.31,.38,.43),hatch*(1.-smoothstep(.12,.48,width)));
 }
 float haze=overhead ? smoothstep(48.,108.,distance_m)*.085 : smoothstep(22.,88.,distance_m)*.42;
 if(lit && detailed && !thermal && !overhead)haze=.34*smoothstep(25.,118.,distance_m);
 ALBEDO=mix(tint,vec3(.8,.85,.86),haze);
}


shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://wide.gdshaderinc"
uniform sampler2D sides : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D restored : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool lit=true;
uniform bool thermal=false;
varying vec3 world;
varying float range_m;
void vertex(){
 world=VERTEX;
 range_m=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
void fragment(){
 vec2 uv0=wide_uv(world.xz);
 bool leaf=UV.x< -11.5 && UV.x> -12.5;
 bool interior=UV.x< -13.5;
 bool blind=UV.x< -14.5;
 bool floor_patch=UV.x< -12.5 && UV.x> -13.5;
 vec3 n=normalize(cross(dFdx(world),dFdy(world)));
 n*=n.y<0. ? -1. : 1.;
 vec3 ray=normalize(CAMERA_POSITION_WORLD-world);
 vec3 colour=COLOR.rgb;
 if(leaf && ray.y<.22)discard;
 if(UV.x>1.5){
  vec4 facade=(lit && !thermal) ? texture(restored,UV-vec2(2.,0.)) : texture(sides,UV-vec2(2.,0.));
  float skyward=smoothstep(-.4,11.,world.y);
  vec3 neutral=mix(vec3(.137,.177,.205),vec3(.317,.375,.412),skyward);
  float lighting=(.78+.22*skyward+clamp(abs(n.x)*.18,0.,.18));
  colour=mix(neutral,facade.rgb*((lit && !thermal) ? lighting : .94),facade.a);
  if(lit && !thermal){
   vec3 coarse=textureLod(restored,UV-vec2(2.,0.),3.8).rgb;
   vec3 detail=clamp(facade.rgb-coarse,vec3(-.09),vec3(.09));
   float sun=abs(dot(n,normalize(vec3(.41253,1.,.77701))));
   colour+=detail*.54*facade.a;
   colour*=mix(vec3(.835,.906,.982),vec3(1.135,1.09,1.014),sun);
   colour*=mix(.68,1.,smoothstep(-.18,1.3,world.y));
  }
  if(thermal)colour=vec3(.10,.137,.177)+vec3(dot(colour,vec3(.04,.09,.04)));
 } else if(!thermal && interior){
  // The inside walls take colour only from the laser survey. Unseen spans are masked.
  float skyward=smoothstep(.15,15.7,world.y);
  vec3 neutral=mix(vec3(.091,.123,.143),vec3(.236,.286,.315),skyward);
  colour=blind ? neutral : mix(neutral,colour*(.66+.23*skyward),.8);
 } else if(!thermal){
  vec3 im=texture(wide_rgb,uv0).rgb;
  vec3 ambient=textureLod(wide_rgb,uv0,3.).rgb;
  float confidence=1.-smoothstep(.15,.43,length(ambient-colour));
  if(leaf){
   confidence*=smoothstep(.012,.065,ambient.g-ambient.b);
   confidence*=smoothstep(.2,.6,ray.y);
  }
  if(floor_patch)confidence*=.72;
  colour=mix(colour,im,confidence*(leaf ? .74 : .96));
  if(lit){
   float diffuse=clamp(dot(n,normalize(vec3(.4125,1.,.7770))),0.,1.);
   colour=clamp(colour+.22*confidence*(im-ambient),vec3(.01),vec3(1.));
   colour*=mix(vec3(.76,.85,.96),vec3(1.13,1.10,1.02),diffuse);
  }
 } else {
  colour=vec3(.10,.137,.177)+vec3(dot(colour,vec3(.04,.09,.04)));
 }
 float haze=overhead ? .085*smoothstep(48.,108.,range_m) : .42*smoothstep(22.,88.,range_m);
 if(lit && !thermal && !overhead)haze=.34*smoothstep(25.,118.,range_m);
 ALBEDO=mix(colour,vec3(.8,.85,.86),haze);
}



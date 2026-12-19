uniform sampler2D close_grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terrain_detail : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D ridges : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D local_grain : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D native_rgb : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ground_laser : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D coverage : filter_linear_mipmap,repeat_disable;
uniform sampler2D material_map : filter_linear_mipmap,repeat_disable;
uniform sampler2D sunlight : filter_linear_mipmap,repeat_disable;
uniform vec2 affine_x;
uniform vec2 affine_z;
uniform vec2 affine_origin;
uniform bool detailed=true;
uniform bool lit=true;
vec2 campus_uv(vec2 p){return (p+vec2(127.4,153.4))/241.;}
vec3 sunlit_ground(vec3 colour,vec2 xz0,vec2 camera_xz){
 vec2 uv=campus_uv(xz0);
 vec3 occlusion=texture(sunlight,uv).rgb;
 float cast=occlusion.r;
 float contact=occlusion.g;
 float overhead_light=occlusion.b;
 // Retain original shadows in the RGB image. Avoid darkening already shaded areas twice.
 float brightness=dot(colour,vec3(.21,.72,.07));
 float weight=smoothstep(.04,.40,brightness);
 vec3 sky=mix(vec3(.86,.95,1.03),vec3(.535,.665,.785),weight);
 vec3 light=mix(vec3(1.115,1.075,1.005),sky,cast);
 light*=1.-(.18+.19*weight)*contact-.055*overhead_light;
 vec4 land=texture(terrain_detail,uv);
 vec2 slope=(land.rg-.50196)*.3333;
 float lambert=dot(normalize(vec3(-slope.x,1.,-slope.y)),normalize(vec3(.41253,1.,.77701)));
 float micro=clamp(land.b-.502,-.31,.31);
 float gain=(1.-cast)*clamp((lambert-.751)*1.6,-.13,.14)+micro*.22;
 float green=land.a*smoothstep(.008,.1,colour.g-colour.b);
 // Subpixel roughness uses local RGB contrast as an artistic material sample.
 // The native georeferenced colour and the comparison grids are independent.
 vec3 lit_colour=colour*light*(1.+gain);
 vec2 p=xz0-vec2(20.);
 vec3 proxy=texture(material_map,(xz0+20.)/80.).rgb;
 float near_core=1.-smoothstep(33.,39.,max(abs(p.x),abs(p.y)));
 float turf=smoothstep(.02,.10,colour.g-colour.b)*smoothstep(.0,.06,colour.g-colour.r);
 vec3 outside=vec3(max(green,turf),smoothstep(.25,.60,brightness)*(1.-turf),1.-smoothstep(.24,.56,brightness));
 vec3 weights=mix(outside,proxy,near_core);
 weights/=max(.68,dot(weights,vec3(1.)));
 vec2 a=mat2(vec2(.976,.216),vec2(-.216,.976))*p;
 vec2 b=mat2(vec2(.592,-.806),vec2(.806,.592))*p;
 vec3 micro_a=texture(close_grain,a/1.94).rgb-vec3(.5);
 vec3 micro_b=texture(close_grain,b/.713).rgb-vec3(.5);
 vec3 detail=micro_a*vec3(.40,.245,.21)+micro_b*vec3(.375,.226,.183);
 float at_range=1.-smoothstep(4.,13.,distance(camera_xz,xz0));
 float amount=dot(weights,detail)*at_range*(1.-.33*cast);
 lit_colour*=1.+clamp(amount,-.20,.20);
 lit_colour*=mix(vec3(1.),vec3(.953,1.087,.932),green);
 return clamp(lit_colour,vec3(.0),vec3(1.0));
}
vec3 survey_rgb(vec2 xz0, vec3 fallback) {
 vec2 uv0=affine_origin+affine_x*xz0.x+affine_z*xz0.y;
 vec2 suv=(xz0+20.0)/80.0;
 float edge=1.0-smoothstep(36.,39.5,max(abs(xz0.x-20.),abs(xz0.y-20.)));
 vec3 support=texture(coverage,suv).rgb;
 vec3 laser=texture(ground_laser,suv).rgb;
 vec2 dx=dFdx(uv0)*.79;
 vec2 dy=dFdy(uv0)*.79;
 vec3 aerial=textureGrad(native_rgb,uv0,dx,dy).rgb;
 vec3 base=mix(vec3(.26,.31,.32),laser,support.g);
 if(!lit) return mix(fallback,mix(base,aerial,support.r),edge);
 vec3 materials=texture(material_map,suv).rgb;
 vec3 shadow=texture(sunlight,campus_uv(xz0)).rgb;
 vec2 texel=1./vec2(textureSize(native_rgb,0));
 float lod0=max(0.,log2(max(length(dx/texel),length(dy/texel))));
 vec3 wide=textureLod(native_rgb,uv0,max(1.9,lod0+1.25)).rgb;
 // Contrast and the lighting normal are computed solely from local original pixels.
 vec3 local=(textureGrad(local_grain,uv0,dx,dy).rgb-.50196)*.33333;
 vec3 weights=vec3(.21,.72,.07);
 float grain=clamp(local.z*(.97+.54*materials.r+.45*materials.g),-.094,.094);
 vec3 colour0=aerial+clamp((aerial-wide)*.54,vec3(-.06),vec3(.06))+grain;
 vec3 terrain=texture(terrain_detail,campus_uv(xz0)).rgb-.50196;
 vec2 slope_map=terrain.xy*(1./3.3);
 vec3 relief=normalize(vec3(-local.x-.70*slope_map.x,.265,-local.y-.70*slope_map.y));
 vec3 sun=normalize(vec3(.41253,1.0,.77701));
 float slope=clamp(dot(relief,sun)-sun.y,-.35,.27);
 float dim=clamp(.65*shadow.r+.20*shadow.g+.39*shadow.b,0.,.9);
 float lightness=1.+slope*(.43+.58*materials.g+.42*materials.r)*(1.-dim);
 colour0=clamp(mix(vec3(dot(colour0,weights)),colour0,1.15)*lightness,vec3(.0),vec3(1.));
 // Highlight measured local troughs and grassy texture only where there is photo contrast.
 vec3 local_edges=textureGrad(ridges,uv0,dx,dy).rgb;
 float near_weight=1.-smoothstep(1.55,3.55,lod0);
 float paving=materials.g*near_weight;
 float blades=materials.r*near_weight;
 float trough=local_edges.r*local_edges.r;
 float tip=local_edges.g*local_edges.g;
 float dry_scale=.43+.57*local_edges.b;
 colour0*=1.0+dry_scale*((.13*tip-.34*trough)*paving+(.24*tip-.20*trough)*blades);
 colour0+=vec3(.012,.016,.005)*blades*tip;
 colour0*=1.+clamp(.22*terrain.b,-.075,.075);
 colour0*=mix(vec3(1.),vec3(.952,1.08,.936),blades*.74);
 // Evaluate the observed tonal ridges at their native positions. The fine lighting
 // fades out with distance. This does not move the ground or change observation UVs.
 if(lod0<1.6){
  vec2 step0=texel*vec2(.41253,.77701);
  vec3 up=textureLod(ridges,uv0+step0,0.).rgb;
  vec3 down=textureLod(ridges,uv0-step0,0.).rgb;
  float adjusted=smoothstep(.15,.83,local_edges.r);
  float occlusion=clamp((up.r+down.r)*.5-local_edges.r,-.34,.21)*adjusted;
  float bevel=clamp(down.r-up.r,-.39,.39);
  float diffuse=clamp(up.g-down.g,-.37,.37);
  float lift=clamp((bevel*.255+occlusion*.36+diffuse*.13)*paving+(diffuse*.29+bevel*.16)*blades,-.16,.155);
  colour0*=1.+lift*(1.-smoothstep(.2,1.6,lod0))*(1.-dim*.58)*dry_scale;
 }
 vec3 colour=mix(base,colour0,support.r);
 colour*=1.+paving*(.085*tip-.095*trough);
 return mix(fallback,colour*mix(.89,1.,support.b),edge);
}


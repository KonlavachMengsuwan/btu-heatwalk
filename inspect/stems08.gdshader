shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D sunlight : filter_linear_mipmap,repeat_disable;
varying vec3 world;
void vertex(){world=VERTEX;}
void fragment(){
 vec3 shade=texture(sunlight,(world.xz+vec2(127.4,153.4))/241.).rgb;
 vec2 radial=normalize(UV);
 float light=dot(radial,normalize(vec2(.41253,.77701)));
 vec3 sun=mix(vec3(.68,.74,.78),vec3(1.13,1.045,.94),smoothstep(-.4,.94,light)*(1.-.70*shade.r));
 vec3 base=COLOR.rgb;
 float tone=dot(base,vec3(.21,.72,.07));
 vec3 tint=mix(vec3(tone),base,.62)*sun*(.95-.17*shade.g);
 float d=distance(world,CAMERA_POSITION_WORLD);
 ALBEDO=mix(tint,vec3(.78,.84,.88),.34*smoothstep(29.,118.,d));
}

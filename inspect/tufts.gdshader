shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,skip_vertex_transform;
uniform sampler2D sunlight : filter_linear_mipmap,repeat_disable;
varying float seed;
varying float reach;
varying vec2 world_uv;
void vertex(){
 vec3 centre=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
 seed=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(5.15,8.52)))*1280.);
 float a=seed*6.28318;
 mat2 orientation=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
 vec3 card=VERTEX;
 card.xz=orientation*VERTEX.xz*min(.153,INSTANCE_CUSTOM.y*.765);
 card.y=(VERTEX.y*1.11-.11)*INSTANCE_CUSTOM.x;
 VERTEX=centre+mat3(VIEW_MATRIX)*card;
 reach=smoothstep(.88,2.7,INSTANCE_CUSTOM.x*505./max(.3,length(centre)));
 world_uv=(MODEL_MATRIX[3].xz+vec2(127.4,153.4))/241.;
}
void fragment(){
 // A subpixel graphic centred on each elevated turf return.
 float x=UV.x+.075*(seed-.5)*pow(1.-UV.y,2.);
 float strand=floor(x*(13.+6.*seed)+seed);
 float t=fract(sin(strand*3.554+seed*3.08)*1421.8);
 float blade=abs(fract(x*(13.+6.*seed)+seed)-.5);
 float h=.37*t+abs(UV.x-.5)*.24;
 float tip=smoothstep(h,h+.3,UV.y);
 if(UV.y<h || blade>reach*(.055+.153*tip+.261*UV.y))discard;
 vec3 shade=texture(sunlight,world_uv).rgb;
 vec3 light=mix(vec3(1.12,1.115,.99),vec3(.68,.77,.78),shade.x)*(1.-.18*shade.y);
 ALBEDO=COLOR.rgb*mix(vec3(.91,.99,.85),vec3(1.22,1.26,.98),t)*(1.16-.48*UV.y)*light;
}


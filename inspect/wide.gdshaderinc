uniform sampler2D wide_rgb : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec2 wide_x;
uniform vec2 wide_z;
uniform vec2 wide_origin;
uniform vec2 delta_x;
uniform vec2 delta_z;
uniform vec2 delta_offset;
uniform bool overhead=false;
vec2 wide_uv(vec2 xz){
 // Image-only adjustment fades to zero at the original 120 m pilot.
 float border=length(xz-clamp(xz,vec2(-48.,-55.),vec2(72.,65.)));
 vec2 shift=delta_offset+(xz.x-20.)*delta_x+(xz.y-20.)*delta_z;
 vec2 p=xz+smoothstep(0.,20.,border)*shift;
 return wide_origin+wide_x*p.x+wide_z*p.y;
}

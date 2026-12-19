shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D rgb : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D signal_map : source_color,filter_nearest,repeat_disable;
uniform bool thermal=false;
#include "res://ground_rgb.gdshaderinc"
void fragment() {
 if(thermal){ALBEDO=texture(signal_map,UV).rgb;}
 else if(detailed){
  vec3 colour=survey_rgb(UV*40.,texture(rgb,UV).rgb);
  ALBEDO=lit ? sunlit_ground(colour,UV*40.,CAMERA_POSITION_WORLD.xz) : colour;
 }
 else {ALBEDO=texture(rgb,UV).rgb;}
}


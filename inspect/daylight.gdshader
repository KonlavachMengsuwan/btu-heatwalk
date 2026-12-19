shader_type sky;
// The sky is scenery only. Its colour and high cloud do not describe the flight conditions.
uniform bool daylight=true;
float hash21(vec2 a){
 vec3 p=fract(vec3(a.xyx)*vec3(.11369,.13787,.11311));
 p+=dot(p,p.yzx+19.19);
 return fract((p.x+p.y)*p.z);
}
float field(vec2 p){
 vec2 i=floor(p);
 vec2 f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
            mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
void sky(){
 vec3 ray=EYEDIR;
 float h=max(.001,ray.y);
 float sun=clamp(dot(ray,normalize(vec3(.4125,1.,.7770))),0.,1.);
 vec3 horizon=vec3(.86,.908,.912);
 vec3 zenith=vec3(.169,.422,.692);
 vec3 s=mix(horizon,zenith,1.-exp(-h*3.5));
 if(daylight && ray.y>.001){
  vec2 p=ray.xz/(h+.055)*vec2(1.14,1.77)+vec2(3.9,4.9);
  float veil=.0;
  float amplitude=.52;
  for(int j=0;j<5;j++){
   veil+=field(p)*amplitude;
   amplitude*=.52;
   p=mat2(vec2(1.71,1.12),vec2(-1.12,1.71))*p+vec2(3.17,-2.61);
  }
  float opacity=smoothstep(.50,.83,veil)*smoothstep(.07,.34,h);
  s=mix(s,mix(vec3(.77,.85,.905),vec3(.995,.99,.97),smoothstep(.44,.8,veil)),opacity*.78);
  s+=vec3(.32,.288,.205)*pow(sun,8.)+vec3(.74,.698,.6)*pow(sun,250.);
 }
 if(ray.y<0.)s=mix(horizon,vec3(.179,.217,.231),smoothstep(.0,.027,-ray.y));
 COLOR=s;
}

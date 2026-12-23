#version 460 core
// Бастау бетінің фоны: теңізде күн шығады (user таңдады, 2026-12-23). Өз суретіміз, дайын материал жоқ.
// K: батырма қанша тартылды (0..1), күн сонша көтеріледі. B: батырманың тынысы (0..1). T: секунд
#include <flutter/runtime_effect.glsl>
precision highp float;
uniform vec2 R;
uniform float T;
uniform float K;
uniform float B;
// Күннің соңғы биіктігі: ашылғанда сағат тұрған шардың дәл артында тұрады
uniform float E;
out vec4 color;

float h(vec2 p){
  vec3 q=fract(vec3(p.xyx)*.1031);
  q+=dot(q,q.yzx+33.33);
  return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
  vec2 i=floor(p),f=fract(p);
  f=f*f*f*(f*(f*6.-15.)+10.);
  return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+1.),f.x),f.y);
}
float fb(vec2 p){
  mat2 m=mat2(.8,.6,-.6,.8);
  float s=0.,a=.5;
  for(int i=0;i<5;i++){
    s+=a*n(p);
    p=m*p*2.03+7.;
    a*=.5;
  }
  return s;
}
vec3 tone(vec3 c){
  c=max(c,0.)*.62;
  return pow(clamp(c*(2.51*c+.03)/(c*(2.43*c+.59)+.14),0.,1.),vec3(.4545));
}
vec3 wv(vec2 p,float q){
  float a=.0;
  vec2 g=vec2(0.);
  float A=1.,F=.55,s=0.;
  for(int i=0;i<13;i++){
    float an=float(i)*2.4;
    vec2 k=normalize(vec2(sin(an)*.9,.75+.5*cos(an*1.7)));
    float x=dot(p,k)*F+T*(.9*sqrt(F)*1.3)+float(i)*1.7;
    float w=exp(sin(x)-1.);
    float dw=w*cos(x);
    float f=A*smoothstep(0.,1.,q/F*2.2);
    a+=w*f;
    g+=k*dw*F*f;
    p-=k*dw*A*.18;
    s+=A;
    A*=.79;
    F*=1.33;
  }
  return vec3(a,g)/s;
}
vec3 sky(vec3 d,vec3 L){
  float y=max(d.y,0.);
  float s=max(dot(d,L),0.);
  vec3 c=mix(mix(vec3(.85,.34,.20),vec3(1.10,.72,.42),K),mix(vec3(.10,.15,.36),vec3(.22,.46,.80),K),smoothstep(0.,.30,y));
  c=mix(c,mix(vec3(.014,.045,.15),vec3(.07,.25,.62),K),smoothstep(.2,.75,y));
  c+=vec3(1.1,.42,.10)*pow(s,9.)*.6;
  c+=vec3(1.3,.8,.4)*pow(s,420.)*1.6;
  vec2 q=vec2(d.x/(y+.13)*.9+T*.01,1.5/(y+.13));
  float w=fb(q);
  c=mix(c,vec3(1.3,.40,.24),smoothstep(.48,.80,w)*.6*smoothstep(.0,.1,y));
  return c;
}
vec3 im(vec2 u,vec2 p){
  vec3 L=normalize(vec3(0.,-.035+E*K,1.));
  vec3 o=vec3(0,1.25,0);
  vec3 d=normalize(vec3(p.x-R.x/R.y*.5,p.y-.40,.86));
  vec3 sk=sky(d,L);
  sk=mix(sk,vec3(2.6,1.7,.8),smoothstep(.99885,.99915,dot(d,L)));
  if(d.y>-.002)return tone(sk);
  float t=-o.y/d.y;
  for(int i=0;i<4;i++){
    vec3 q=o+d*t;
    float y=wv(q.xz,40./t).x*.75;
    t=(y-o.y)/d.y;
  }
  vec3 q=o+d*t;
  vec3 w=wv(q.xz,40./t);
  vec3 kd=normalize(vec3(0.,-.06,.86));
  vec2 kq=(o-kd*o.y/kd.y).xz;
  vec2 kv=(q.xz-kq)*vec2(1.,.55);
  float kr=length(kv),rg=0.,rl=0.;
  for(int i=0;i<3;i++){
    float ph=fract(T/7.5+float(i)/3.);
    float e=(kr-ph*7.)/(.30+ph*.75);
    float a=exp(-e*e)*sin(3.1416*min(ph*1.6,1.)*.5)*(1.-ph)*(1.-K);
    rg+=e*a;
    rl+=a;
  }
  vec2 kn=kv/max(kr,.05)*rg*.55;
  vec3 N=normalize(vec3(-w.y*1.7+kn.x,1.,-w.z*1.7+kn.y));
  N=normalize(mix(N,vec3(0,1,0),smoothstep(4.,60.,t)*.75));
  float F=.02+.98*pow(1.-max(dot(N,-d),0.),5.);
  vec3 r=reflect(d,N);
  r.y=abs(r.y);
  vec3 c=mix(vec3(.004,.030,.050)+vec3(.02,.12,.12)*w.x*.9,sky(r,L)*.95,F);
  c+=mix(vec3(2.6,1.15,.42),vec3(2.4,1.9,1.2),K)*pow(max(dot(r,L),0.),190.)*1.5;
  c=mix(c,mix(vec3(.9,.36,.17),sk,.5),smoothstep(12.,120.,t)*.75);
  c+=vec3(1.5,.80,.36)*rl*.10*smoothstep(.0,.30,u.y)+vec3(1.3,.62,.24)*exp(-kr*kr*.22)*B*(1.-K)*.26;
  return tone(c);
}
void main() {
  vec2 f = FlutterFragCoord().xy;
  f.y = R.y - f.y;
  color = vec4(im(f / R, f / R.y) + (h(f) - .5) / 255., 1.);
}

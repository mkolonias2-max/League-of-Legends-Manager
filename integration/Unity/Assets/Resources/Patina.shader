Shader "League/Patina" {
 Properties { _Team("Livery",Color)=(1,1,1,1) _Accent("Element",Color)=(1,1,1,1) }
 SubShader {
  Tags { "RenderType"="Opaque" }
  Pass {
   Name "FACETS"
   Cull Off
   CGPROGRAM
   #pragma target 3.0
   #pragma vertex sculpt
   #pragma fragment glaze
   #include "UnityCG.cginc"
   float4 _Team, _Accent, _LMPoint, _LMFlare;
   float _LMClock, _LMArena;
   struct model { float4 v:POSITION; float3 n:NORMAL; float4 dye:COLOR; float3 rest:TEXCOORD0; };
   struct view { float4 pos:SV_POSITION; float3 n:TEXCOORD0; float3 world:TEXCOORD1;
                 float4 tint:TEXCOORD2; float3 surface:TEXCOORD3; float3 detail:TEXCOORD4; };
   view sculpt(model a) {
    view o;
    float tag=fmod(floor(a.dye.a*255.0+0.5),128.0);
    float3 p=mul(unity_ObjectToWorld,a.v).xyz;
    if (tag==8) p.xz+=float2(.048,.016)*sin(1.43*_LMClock+p.x+p.z*.61)*saturate(.38*p.y);
    o.world=p;
    o.pos=mul(UNITY_MATRIX_VP,float4(p,1));
    o.n=UnityObjectToWorldNormal(a.n);
    float3 dye=a.dye.rgb;
    if (tag==3 || tag==4) dye*=_Team.rgb;
    if (tag==5 || tag==6) dye*=_Accent.rgb;
    float glow=(tag==2 || tag==4 || tag==6)?1.0:0.0;
    o.tint=float4(dye,glow);
    o.surface=float3(tag==1?1.0:0.0,tag==7?1.0:0.0,tag==3 || tag==5?1.0:0.0);
    // Cloth, face plates, and scales use the bind-space coordinates to
    // prevent the material pattern swimming as the figure moves.
    o.detail=(dot(abs(a.rest),float3(1,1,1))>.0001)?a.rest:p;
    return o;
   }
   float4 glaze(view i):SV_Target {
    float3 p=i.world;
    float3 N=normalize(i.n);
    float3 V=normalize(_WorldSpaceCameraPos-p);
    if(dot(V,N)<0) N=-N;
    float wet=i.surface.y;
    if(wet>.5) {
     float2 tide=float2(sin(p.z*4.3+p.x*2.7+_LMClock*1.6),cos(p.x*3.2+p.z*1.9-_LMClock));
     N=normalize(float3(tide.x*.19,1,tide.y*.2));
    }
    const float3 L=float3(-.536,.765,-.358);
    float light=saturate(dot(L,N));
    float bounce=saturate(dot(float3(.79,.34,.51),N));
    float3 diffuse=lerp(float3(.206,.172,.252),float3(.423,.49,.648),N.y*.5+.5)
           +float3(.686,.619,.571)*light+float3(.076,.199,.245)*bounce;
    float edge=pow(1-saturate(dot(V,N)),3.0);
    float metal=i.surface.x;
    float spec=pow(saturate(dot(N,normalize(L+V))),lerp(18.0,66.0,metal));
    float3 q=i.detail;
    float cloth=i.surface.z;
    float warp=sin(q.x*131+q.z*43)*sin(q.y*147-q.z*95);
    float rock=sin(q.x*17+2.6*sin(q.z*11))*sin(q.z*23+q.y*13+2.2*sin(q.x*9));
    float abrasion=sin(q.x*83+q.z*41+sin(q.y*39))*sin(q.y*68-q.z*34);
    float3 rgb=i.tint.rgb*diffuse*(1.0+.070*(1-cloth)*rock+.083*cloth*warp+.035*metal*abrasion);
    rgb+=cloth*i.tint.rgb*pow(saturate(dot(L,normalize(N+.10*V))),4)*.13;
    rgb+=wet*float3(.025,.100,.14)*pow(saturate(.55+.45*sin(q.x*9.1+q.z*6.7+_LMClock*1.76+sin(q.z*3.1))),5);
    rgb+=float3(.99,.78,.51)*spec*(.075+.74*metal+.27*wet);
    rgb+=float3(.31,.62,.91)*edge*(.133+metal*.87+wet*.45);
    float sheen=saturate(1.0-abs(reflect(-V,N).y-.31)*4.0);
    rgb+=metal*sheen*sheen*i.tint.rgb*.57;
    rgb=lerp(rgb,i.tint.rgb*(1.39+.117*sin(_LMClock*2.05+p.x*1.37)),i.tint.w);
    float3 toLight=_LMPoint.xyz-p;
    float d2=dot(toLight,toLight);
    rgb+=_LMFlare.rgb*(.39+.61*saturate(dot(N,toLight)*rsqrt(d2+.02)))/(1+.59*d2);
    float radial=length(p.xz);
    float fog=lerp(smoothstep(20.5,31.0,max(abs(p.x),abs(p.z))),smoothstep(8.5,26.0,radial),_LMArena);
    float3 dusk=lerp(float3(.039,.071,.12),float3(.196,.267,.344),saturate(.058*p.y));
    rgb=lerp(rgb,dusk,fog*.92);
    return float4(rgb,1);
   }
   ENDCG
  }
 }
}

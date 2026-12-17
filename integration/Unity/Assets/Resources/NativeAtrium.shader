Shader "League/NativeAtrium" {
 Properties { _Color("Colour", Color)=(1,1,1,1) _Glow("Glow",Float)=0 }
 SubShader {
 Tags { "RenderType"="Opaque" }
 Pass {
 CGPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #include "UnityCG.cginc"
 float4 _Color; float _Glow;
 struct Vary { float4 pos:SV_POSITION;float3 world:TEXCOORD0;float3 normal:TEXCOORD1; };
 Vary vert(appdata_base v){Vary o;o.pos=UnityObjectToClipPos(v.vertex);o.world=mul(unity_ObjectToWorld,v.vertex).xyz;o.normal=UnityObjectToWorldNormal(v.normal);return o;}
 fixed4 frag(Vary i):SV_Target {
 float3 n=normalize(i.normal),v=normalize(_WorldSpaceCameraPos-i.world);
 float rim=pow(1-saturate(dot(n,v)),3);
 float light=.48+.45*saturate(dot(n,normalize(float3(-.6,.8,-.4))));
 float sweep=.5+.5*sin(i.world.z*.38+i.world.y*.6-_Time.y*.7);
 float3 c=_Color.rgb*(light+.16*sweep)+float3(.08,.14,.21)*rim+_Color.rgb*_Glow*(.72+.28*sweep);
 float fog=saturate(length(i.world-_WorldSpaceCameraPos)*.022);
 return fixed4(lerp(c,float3(.025,.049,.09),fog*.63),1);
 }
 ENDCG
 }
 }
}
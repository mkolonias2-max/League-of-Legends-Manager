Shader "League/Shade" {
 SubShader {
  Tags { "Queue"="Transparent" "RenderType"="Transparent" }
  Pass {
   Lighting Off Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
   CGPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "UnityCG.cginc"
   struct vtx {float4 p:POSITION; float2 uv:TEXCOORD0; half4 col:COLOR;};
   struct screenPoint {float4 p:SV_POSITION; float2 uv:TEXCOORD0; half4 col:COLOR;};
   screenPoint vert(vtx v) {
    screenPoint o; o.p=UnityObjectToClipPos(v.p); o.uv=v.uv; o.col=v.col; return o;
   }
   half4 frag(screenPoint i):SV_Target {
    half k=saturate(1-dot(i.uv,i.uv));
    return half4(i.col.rgb,i.col.a*k*k);
   }
   ENDCG
  }
 }
}

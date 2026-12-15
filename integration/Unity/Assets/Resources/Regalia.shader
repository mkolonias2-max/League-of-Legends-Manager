Shader "League/Regalia" {
 Properties { _Team("Livery",Color)=(1,1,1,1) _Accent("Element",Color)=(1,1,1,1) }
 SubShader {
  Tags { "Queue"="Geometry+15" "RenderType"="Opaque" }
  // Project the posed silhouette across the stone. Stencil limits the contribution
  // to a single layer where the flattened triangles of the rig overlap.
  Pass {
   Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
   Stencil { Ref 4 ReadMask 4 WriteMask 4 Comp NotEqual Pass Replace }
   CGPROGRAM
   #pragma vertex castShadow
   #pragma fragment shadowInk
   #include "UnityCG.cginc"
   struct shadowVertex { float4 pos:SV_POSITION; };
   shadowVertex castShadow(float4 vertex:POSITION) {
    shadowVertex o;
    float3 w=mul(unity_ObjectToWorld,vertex).xyz;
    w.xz+=float2(.57,.33)*max(0,w.y);
    w.y=.036;
    o.pos=mul(UNITY_MATRIX_VP,float4(w,1));
    return o;
   }
   half4 shadowInk(shadowVertex i):SV_Target { return half4(.015,.021,.058,.49); }
   ENDCG
  }
  UsePass "League/Patina/FACETS"
 }
}

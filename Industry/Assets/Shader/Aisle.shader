Shader "Industry/Aisle"
{
    Properties
    {
        _Line ("Outline", Color) = (.32, .40, .48, 1)
        _Face ("Face", Color) = (.83, .88, .92, 1)
        _PalletOrange ("Pallet on floor", Color) = (1, .78, .48, 1)
        [PerRendererData] _BinTint ("Bin button color", Color) = (1, 1, 1, 1)
        _Thickness ("Line width", Range(.5, 2.5)) = 1.05
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" }
        Pass
        {
            ZWrite On
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            half4 _Line, _Face, _PalletOrange, _BinTint;
            float _Thickness, _AisleFocus, _Highlighted, _Projection, _Pallet, _Problem, _Marked;
            float4 _RackPlane;
            // From the model's own space to the space of its rack section,
            // where the marked areas below are given. It doesn't change when
            // the floor overview squeezes the rack.
            float4x4 _RackSpace;
            // The rack members around each empty or inactive bin of one rack
            // section: center xy and half size zw. One per bin (AisleRack.Capacity).
            float4 _Marks[12];

            struct Fragment
            {
                float4 position : SV_POSITION;
                float2 uv : TEXCOORD0;
                float depth : TEXCOORD1;
                half light : TEXCOORD2;
                float2 local : TEXCOORD3;
            };

            Fragment vert(appdata_full v)
            {
                Fragment o;
                o.position = UnityObjectToClipPos(v.vertex);
                o.uv = v.texcoord.xy;
                float4 world = mul(unity_ObjectToWorld, v.vertex);
                o.depth = dot(_RackPlane, world);
                o.light = dot(UnityObjectToWorldNormal(v.normal), half3(-.27, .91, -.31));
                o.local = mul(_RackSpace, v.vertex).xy;
                return o;
            }

            half4 frag(Fragment i) : SV_Target
            {
                // Fade the whole selection together, keeping the button hue
                // and enough opacity to see the selected position at all times.
                half fade = .5 + .5 * sin(_Time.y * 2.5);

                // Measure edge distances in pixels, so the lines stay legible
                // from the floor overview through the close-up flight.
                float2 pixels = min(i.uv, 1 - i.uv) / max(fwidth(i.uv), .00001);
                float edge = min(pixels.x, pixels.y);
                float scale = clamp(_ScreenParams.y / 960, .85, 2);

                if (_Projection > .5)
                {
                    clip(_AisleFocus - .001);
                    clip(1 - abs(i.depth));
                    half alpha = .34 + .20 * fade * _Highlighted;
                    return half4(_BinTint.rgb, _BinTint.a * alpha * _AisleFocus);
                }

                float width = _Thickness * scale * (1 - .26 * _Pallet);
                half stroke = 1 - smoothstep(width - .5, width + .5, edge);

                // Leave only the selected rack visible at the end of the flight.
                half opacity = abs(i.depth) > 1 ? 1 - _AisleFocus : 1;
                clip(opacity - .001);
                half3 fill = _Face.rgb * (.90 + .28 * i.light - .18 * _Pallet);
                half3 ink = _Line.rgb * (1 - .18 * _Pallet);

                // The uprights, beams and support bars around an empty or
                // inactive bin turn orange, like a selection, in every view.
                half marked = _Marked;
                for (int k = 0; k < 12; k++)
                {
                    float2 outside = abs(i.local - _Marks[k].xy) - _Marks[k].zw;
                    marked = max(marked, step(max(outside.x, outside.y), -.0001));
                }

                // Every pallet is orange on the floor overview. Up close only a
                // pallet in a problem bin stays orange. All of it pulses gently.
                half orange = max(_Pallet * max(1 - _AisleFocus, _Problem), marked)
                    * lerp(.8, 1, fade);
                fill = lerp(fill, _PalletOrange.rgb * (.94 + .12 * i.light), orange);
                ink = lerp(ink, _PalletOrange.rgb * .8, orange);
                half3 rgb = lerp(fill, ink, stroke);
                return half4(rgb, opacity);
            }
            ENDCG
        }
    }
}

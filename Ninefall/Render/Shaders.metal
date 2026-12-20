#include <metal_stdlib>
using namespace metal;

// Must match QuadInstance in Renderer.swift (64-byte stride).
struct QuadInstance {
    float2 center;      // points, top-left origin
    float2 size;        // points
    float4 color;       // straight alpha
    float4 glyphColor;  // straight alpha
    float  radius;      // corner radius, points
    float  glyph;       // atlas index, < 0 for none
    float  stroke;      // > 0 draws only an outline of this width
    float  pad;
};

struct Uniforms {
    float2 viewSize;
};

struct VOut {
    float4 position [[position]];
    float2 local;
    float2 halfSize;
    float2 uv;
    float4 color;
    float4 glyphColor;
    float  radius;
    float  glyph;
    float  stroke;
};

constant float GLYPH_COUNT = 10.0;

vertex VOut quadVertex(uint vid [[vertex_id]],
                       uint iid [[instance_id]],
                       constant Uniforms& u [[buffer(0)]],
                       device const QuadInstance* instances [[buffer(1)]]) {
    const float2 corners[4] = { float2(-0.5, -0.5), float2(0.5, -0.5), float2(-0.5, 0.5), float2(0.5, 0.5) };
    QuadInstance q = instances[iid];
    float2 expanded = q.size + 2.0;            // margin for antialiasing
    float2 local = corners[vid] * expanded;
    float2 p = q.center + local;

    VOut o;
    o.position = float4(p.x / u.viewSize.x * 2.0 - 1.0, 1.0 - p.y / u.viewSize.y * 2.0, 0.0, 1.0);
    o.local = local;
    o.halfSize = q.size * 0.5;
    o.uv = local / q.size + 0.5;
    o.color = q.color;
    o.glyphColor = q.glyphColor;
    o.radius = q.radius;
    o.glyph = q.glyph;
    o.stroke = q.stroke;
    return o;
}

fragment float4 quadFragment(VOut in [[stage_in]],
                             texture2d<float> atlas [[texture(0)]]) {
    constexpr sampler s(filter::linear, mip_filter::linear, address::clamp_to_edge);

    // Rounded-rect signed distance, in points.
    float2 b = in.halfSize;
    float r = min(in.radius, min(b.x, b.y));
    float2 q = abs(in.local) - b + r;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    float aa = max(fwidth(d), 0.0001);
    float coverage = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    if (in.stroke > 0.0) {
        coverage *= smoothstep(-in.stroke - aa * 0.5, -in.stroke + aa * 0.5, d);
    }

    float baseA = in.color.a * coverage;
    float3 baseRGB = in.color.rgb * baseA;

    float glyphA = 0.0;
    if (in.glyph >= 0.0 && all(in.uv >= 0.0) && all(in.uv <= 1.0)) {
        float2 auv = float2((in.glyph + in.uv.x) / GLYPH_COUNT, in.uv.y);
        glyphA = atlas.sample(s, auv).a * in.glyphColor.a;
    }

    // Premultiplied "glyph over base".
    float3 rgb = in.glyphColor.rgb * glyphA + baseRGB * (1.0 - glyphA);
    float a = glyphA + baseA * (1.0 - glyphA);
    return float4(rgb, a);
}

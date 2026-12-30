/// The visualizer as it stands in front of the MacAMP picture: only its lights are drawn and
/// everything between them stays clear, in two colours taken from the cover.
///
/// Compiled together with ``MetalShaders``, whose types and vertex function it uses. The
/// colours that come out are premultiplied, as Core Animation expects of a clear layer.
///
/// Everything is measured in points, so bars and lines look the same on every display.
enum StageShaders {
    static let source = """

    constant float STAGE_EDGE = 48.0;

    static float2 stage_point(float2 uv, constant VizUniforms& u) {
        return uv * u.resolution / max(u.scale, 1.0);
    }

    static float stage_hash(float2 p) {
        return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
    }

    static float4 stage_light(float3 color, float alpha) {
        float a = clamp(alpha, 0.0, 1.0);
        return float4(color * a, a);
    }

    // Bars of small blocks with a white mark falling after each peak, mirrored in the water.
    fragment float4 stage_bars(VertexOut in [[stage_in]],
                               constant float* bars [[buffer(0)]],
                               constant VizUniforms& u [[buffer(3)]],
                               constant float* peaks [[buffer(4)]]) {
        float2 size = u.resolution / max(u.scale, 1.0);
        float2 p = stage_point(in.uv, u);
        uint count = max(u.barCount, 1u);
        float slot = (size.x - 2.0 * STAGE_EDGE) / float(count);
        float along = (p.x - STAGE_EDGE) / slot;
        if (along < 0.0 || along >= float(count)) { return float4(0.0); }
        uint index = uint(along);
        float side = abs(fract(along) - 0.5) * slot;
        float column = 1.0 - smoothstep(slot * 0.34, slot * 0.34 + 0.8, side);

        float ground = size.y * 0.2;
        float reach = size.y * 0.56;
        float up = p.y - ground;
        bool mirrored = up < 0.0;
        float height = mirrored ? -up : up;
        const float pitch = 6.5;
        float block = floor(height / pitch);
        float inBlock = height - block * pitch;
        float filled = smoothstep(0.9, 1.5, inBlock) * (1.0 - smoothstep(5.0, 5.6, inBlock));
        float lit = step((block + 1.0) * pitch, bars[index] * reach + 0.5);

        float3 color = mix(u.accentLow.rgb, u.accent.rgb, smoothstep(0.05, 0.75, height / reach));
        float alpha = column * filled * lit * 0.94;

        float peak = max(peaks[index] * reach, 0.0);
        float mark = column * (1.0 - smoothstep(1.0, 1.7, abs(height - peak - 5.0))) * step(pitch, peak);
        color = mix(color, float3(1.0), mark);
        alpha = max(alpha, mark * 0.92);
        if (mirrored) { alpha *= 0.3 * (1.0 - smoothstep(0.0, ground * 0.9, height)); }
        return stage_light(color, alpha);
    }

    static float stage_wave_at(constant float* waveform, float along, uint count) {
        float place = clamp(along, 0.0, 1.0) * float(count - 1u);
        uint index = min(uint(place), count - 2u);
        return mix(waveform[index], waveform[index + 1u], smoothstep(0.0, 1.0, place - float(index)));
    }

    // One bright line with two faint echoes, like the trace of an oscilloscope.
    fragment float4 stage_oscilloscope(VertexOut in [[stage_in]],
                                       constant float* waveform [[buffer(1)]],
                                       constant VizUniforms& u [[buffer(3)]]) {
        float2 size = u.resolution / max(u.scale, 1.0);
        float2 p = stage_point(in.uv, u);
        uint count = max(u.waveCount, 2u);
        float along = (p.x - STAGE_EDGE) / (size.x - 2.0 * STAGE_EDGE);
        float ends = smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.88, 1.0, along));
        float middle = size.y * 0.47;
        float reach = size.y * 0.3;
        float step_x = 1.5 / (size.x - 2.0 * STAGE_EDGE);
        float here = stage_wave_at(waveform, along, count) * ends;
        float next = stage_wave_at(waveform, along + step_x, count) * ends;
        float3 color = mix(u.accentLow.rgb, u.accent.rgb, clamp(along, 0.0, 1.0));

        float3 light = float3(0.0);
        float alpha = 0.0;
        const float strengths[3] = { 1.0, 0.6, -0.45 };
        const float shades[3] = { 1.0, 0.5, 0.36 };
        for (uint i = 0u; i < 3u; i++) {
            float y = middle + here * reach * strengths[i];
            float slope = (next - here) * reach * strengths[i] / 1.5;
            float away = abs(p.y - y) / sqrt(1.0 + slope * slope);
            float core = 1.0 - smoothstep(1.3, 2.6, away);
            float glow = exp(-away * 0.075) * 0.55;
            float strength = max(core, glow) * shades[i] * ends;
            float3 tint = i == 0u ? mix(color, float3(1.0), core * 0.72) : color;
            light = mix(light, tint, strength * (1.0 - alpha * 0.5));
            alpha = max(alpha, strength);
        }
        return alpha > 0.002 ? float4(light * alpha, alpha) : float4(0.0);
    }

    // Sparks rising from the street: each one as bright as the part of the sound below it.
    fragment float4 stage_particles(VertexOut in [[stage_in]],
                                    constant float* bars [[buffer(0)]],
                                    constant VizUniforms& u [[buffer(3)]]) {
        float2 size = u.resolution / max(u.scale, 1.0);
        float2 p = stage_point(in.uv, u);
        float t = u.time * float(u.motionEnabled);
        uint count = max(u.barCount, 1u);
        float3 light = float3(0.0);
        float alpha = 0.0;
        for (uint layer = 0u; layer < 3u; layer++) {
            float cell = 56.0 + 30.0 * float(layer);
            float speed = 26.0 + 20.0 * float(layer);
            float2 moved = float2(p.x, p.y - t * speed);
            float2 home = floor(moved / cell);
            for (int dy = -1; dy <= 1; dy++) {
                for (int dx = -1; dx <= 1; dx++) {
                    float2 id = home + float2(dx, dy);
                    float2 seed = id + float(layer) * 17.0;
                    float2 place = float2(stage_hash(seed), stage_hash(seed + 3.7));
                    float sway = sin(t * 0.9 + place.x * 6.28) * 6.0;
                    float2 spark = (id + place) * cell + float2(sway, t * speed);
                    float level = bars[min(uint(clamp(spark.x / size.x, 0.0, 0.999) * float(count)), count - 1u)];
                    float high = clamp(spark.y / size.y, 0.0, 1.0);
                    float fade = (1.0 - smoothstep(0.45, 0.95, high)) * smoothstep(0.0, 0.08, high);
                    float strength = fade * smoothstep(0.24 * stage_hash(seed + 9.1), 0.46, level + 0.02);
                    float away = distance(p, spark);
                    float core = 1.0 - smoothstep(1.2 + 0.4 * float(layer), 2.8 + 0.9 * float(layer), away);
                    float glow = exp(-away * 0.13) * 0.62;
                    float amount = max(core, glow) * strength;
                    float3 tint = mix(u.accentLow.rgb, u.accent.rgb, stage_hash(seed + 5.3));
                    light += mix(tint, float3(1.0), core * 0.6) * amount;
                    alpha += amount;
                }
            }
        }
        alpha = min(alpha, 1.0);
        return float4(min(light, float3(alpha)), alpha);
    }

    // Curtains of light over the roofs, one for the low, the middle and the high part.
    fragment float4 stage_aurora(VertexOut in [[stage_in]],
                                 constant float* bars [[buffer(0)]],
                                 constant VizUniforms& u [[buffer(3)]]) {
        uint count = max(u.barCount, 3u);
        uint third = count / 3u;
        float3 energy = float3(0.0);
        for (uint i = 0u; i < third; i++) {
            energy += float3(bars[i], bars[third + i], bars[2u * third + i]);
        }
        energy /= float(third);
        energy = clamp(energy * float3(1.1, 1.5, 2.2), 0.0, 1.0);
        float t = u.time * float(u.motionEnabled) * 0.32;
        float x = in.uv.x * 6.2831853;
        float3 light = float3(0.0);
        float alpha = 0.0;
        for (uint i = 0u; i < 3u; i++) {
            float phase = float(i) * 2.1;
            float foot = 0.46 + 0.1 * float(i)
                + 0.055 * sin(x * (0.8 + 0.35 * float(i)) + t * 1.7 + phase)
                + 0.03 * sin(x * 2.3 - t * 2.6 + phase);
            float up = in.uv.y - foot;
            float folds = 0.62 + 0.38 * sin(x * 7.0 + 3.0 * sin(x * 1.4 + t * 2.0) + phase + t * 3.0);
            float length_up = 0.16 + 0.3 * energy[i];
            float curtain = smoothstep(-0.012, 0.012, up) * exp(-max(up, 0.0) / length_up * 2.6);
            float seam = exp(-abs(up) * 130.0) * 0.8;
            float strength = (curtain * folds + seam) * (0.1 + 0.72 * energy[i]);
            float3 tint = mix(u.accentLow.rgb, u.accent.rgb, i == 0u ? 0.0 : (i == 1u ? 1.0 : 0.5));
            light += tint * strength;
            alpha += strength;
        }
        alpha = min(alpha, 0.9);
        return float4(min(light, float3(alpha)), alpha);
    }
    """
}

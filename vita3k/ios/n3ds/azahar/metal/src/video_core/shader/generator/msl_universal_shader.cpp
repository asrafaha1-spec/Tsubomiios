// Copyright 2026 Hinoki
// Licensed under GPLv3 or any later version
// Refer to the LICENSE.txt file included.

#include <fmt/format.h>
#include "video_core/shader/generator/msl_universal_shader.h"

namespace Pica::Shader::Generator::MSL {

namespace {

enum Flags : u32 {
    // 0 to 7: which stages write the combiner buffer (TextureConfig::combiner_buffer_input)
    TEXTURE2_COORD1 = 1u << 8,
    FOG = 1u << 9,
    FOG_FLIP = 1u << 10,
    W_BUFFER = 1u << 11,
    DEPTH_FROM_POSITION = 1u << 12, // the vertex shader made the final depth
    DEPTH_FROM_W = 1u << 13,        // the exact W-buffer depth comes interpolated
    PROJECTION = 1u << 14,
    SCISSOR_OUTSIDE = 1u << 15,
    SCISSOR_INSIDE = 1u << 16,
    TEXTURE0 = 1u << 17,       // 18 and 19: the other two
    DEPTH_GREATER = 1u << 20,  // which way DEPTH_FROM_W is clamped, like the programs made for a draw
};

constexpr std::string_view Source = R"(
struct LightSrc {
    float3 specular_0;
    float3 specular_1;
    float3 diffuse;
    float3 ambient;
    float3 position;
    packed_float3 spot_direction;
    float dist_atten_bias;
    float dist_atten_scale;
};

struct FSUniforms {
    int framebuffer_scale;
    int alphatest_ref;
    float depth_scale;
    float depth_offset;
    float shadow_bias_constant;
    float shadow_bias_linear;
    int scissor_x1;
    int scissor_y1;
    int scissor_x2;
    int scissor_y2;
    int fog_lut_offset;
    int proctex_noise_lut_offset;
    int proctex_color_map_offset;
    int proctex_alpha_map_offset;
    int proctex_lut_offset;
    int proctex_diff_lut_offset;
    float proctex_bias;
    int shadow_texture_bias;
    int4 lighting_lut_offset[6];
    float3 fog_color;
    float2 proctex_noise_f;
    float2 proctex_noise_a;
    float2 proctex_noise_p;
    float3 lighting_global_ambient;
    LightSrc light_src[8];
    float4 const_color[6];
    float4 tev_combiner_buffer_color;
    float3 tex_lod_bias;
    float4 tex_border_color[3];
    float4 blend_color;
};

struct UniversalConfig {
    uint4 stages[6];
    uint flags;
    uint alpha_func;
    uint border;
    uint pad;
};

struct FSInput {
    float4 position [[position]];
    interp_color_t primary_color [[user(primary_color)]];
    float2 texcoord0 [[user(texcoord0)]];
    float2 texcoord1 [[user(texcoord1)]];
    float2 texcoord2 [[user(texcoord2)]];
    float texcoord0_w [[user(texcoord0_w)]];
    float w_depth [[user(w_depth)]];
};

static half4 Round(half4 x) {
    return round(x * 255.0h) * (1.0h / 255.0h);
}

static float Lod(float2 coord) {
    const float2 d = max(abs(dfdx(coord)), abs(dfdy(coord)));
    return log2(max(d.x, d.y));
}

static half4 Sample(constant FSUniforms& fs, uint border, texture2d<float> tex, sampler samp, float2 coord, uint unit) {
#ifdef HARDWARE_LOD
    const float4 color = tex.sample(samp, coord, bias(fs.tex_lod_bias[unit]));
#else
    const float4 color = tex.sample(samp, coord, level(Lod(coord * float2(tex.get_width(), tex.get_height())) + fs.tex_lod_bias[unit]));
#endif
    const bool outside = ((border >> (2u * unit) & 1u) != 0u && (coord.x < 0.0f || coord.x > 1.0f)) ||
                         ((border >> (2u * unit + 1u) & 1u) != 0u && (coord.y < 0.0f || coord.y > 1.0f));
    return half4(outside ? fs.tex_border_color[unit] : color);
}

static half3 ColorModifier(uint modifier, half4 c) {
    half3 value;
    switch (modifier >> 1u) {
    case 0u: value = c.rgb; break;
    case 1u: value = c.aaa; break;
    case 2u: value = c.rrr; break;
    case 4u: value = c.ggg; break;
    case 6u: value = c.bbb; break;
    default: return half3(0.0h);
    }
    return (modifier & 1u) != 0u ? half3(1.0h) - value : value;
}

static half AlphaModifier(uint modifier, half4 c) {
    half value;
    switch (modifier >> 1u) {
    case 0u: value = c.a; break;
    case 1u: value = c.r; break;
    case 2u: value = c.g; break;
    default: value = c.b; break;
    }
    return (modifier & 1u) != 0u ? 1.0h - value : value;
}

// The colour (rgb) with one operation and the alpha with another
static half3 CombineColor(uint operation, half3 a, half3 b, half3 c) {
    switch (operation) {
    case 0u: return a;
    case 1u: return a * b;
    case 2u: return a + b;
    case 3u: return a + b - 0.5h;
    case 4u: return mix(b, a, c);
    case 5u: return a - b;
    case 6u:
    case 7u: return half3(dot(a - 0.5h, b - 0.5h) * 4.0h);
    case 8u: return fma(a, b, c);
    case 9u: return min(a + b, half3(1.0h)) * c;
    default: return half3(0.0h);
    }
}

static half CombineAlpha(uint operation, half a, half b, half c) {
    switch (operation) {
    case 0u: return a;
    case 1u: return a * b;
    case 2u: return a + b;
    case 3u: return a + b - 0.5h;
    case 4u: return mix(b, a, c);
    case 5u: return a - b;
    case 8u: return fma(a, b, c);
    case 9u: return min(a + b, 1.0h) * c;
    default: return 0.0h;
    }
}

struct Result {
    float4 color;
    float depth;
};

static Result Run(FSInput in, constant FSUniforms& fs, constant UniversalConfig& cfg, const device lut_t* lut_lf,
                  texture2d<float> tex0, texture2d<float> tex1, texture2d<float> tex2, sampler samp0, sampler samp1, sampler samp2) {
    Result result;
    const uint flags = cfg.flags;

    const bool inside = in.position.x >= float(fs.scissor_x1) && in.position.y >= float(fs.scissor_y1) &&
                        in.position.x < float(fs.scissor_x2) && in.position.y < float(fs.scissor_y2);
    if (((flags & SCISSOR_OUTSIDE) != 0u && inside) || ((flags & SCISSOR_INSIDE) != 0u && !inside)) {
        discard_fragment();
    }

    float depth;
    if ((flags & DEPTH_FROM_POSITION) != 0u) {
        depth = in.position.z;
    } else if ((flags & DEPTH_FROM_W) != 0u) {
        depth = (flags & DEPTH_GREATER) != 0u ? max(in.w_depth, in.position.z) : min(in.w_depth, in.position.z);
    } else {
        depth = -in.position.z * fs.depth_scale + fs.depth_offset;
        if ((flags & W_BUFFER) != 0u) {
            depth /= in.position.w;
        }
    }
    result.depth = depth;

    // By the numbers of the sources
    half4 sources[16];
    for (uint i = 0u; i < 16u; i++) {
        sources[i] = half4(0.0h);
    }
    sources[0] = Round(half4(in.primary_color));
    // (the units are switched on for the whole draw, so the derivatives inside are defined)
    if ((flags & TEXTURE0) != 0u) {
        if ((flags & PROJECTION) != 0u) {
            const float2 coord = in.texcoord0 / in.texcoord0_w;
            const bool outside = ((cfg.border & 1u) != 0u && (in.texcoord0.x < 0.0f || in.texcoord0.x > 1.0f)) ||
                                 ((cfg.border & 2u) != 0u && (in.texcoord0.y < 0.0f || in.texcoord0.y > 1.0f));
            const float4 color = tex0.sample(samp0, coord);
            sources[3] = half4(outside ? fs.tex_border_color[0] : color);
        } else {
            sources[3] = Sample(fs, cfg.border, tex0, samp0, in.texcoord0, 0u);
        }
    }
    if ((flags & TEXTURE1) != 0u) {
        sources[4] = Sample(fs, cfg.border, tex1, samp1, in.texcoord1, 1u);
    }
    if ((flags & TEXTURE2) != 0u) {
        sources[5] = Sample(fs, cfg.border, tex2, samp2, (flags & TEXTURE2_COORD1) != 0u ? in.texcoord1 : in.texcoord2, 2u);
    }

    half4 next_buffer = half4(fs.tev_combiner_buffer_color);
    for (uint i = 0u; i < 6u; i++) {
        const uint4 stage = cfg.stages[i];
        // (a stage that hands on what it got: no rounding there either)
        const uint color_scale = (stage.w & 3u) < 3u ? 1u << (stage.w & 3u) : 1u;
        const uint alpha_scale = (stage.w >> 16u & 3u) < 3u ? 1u << (stage.w >> 16u & 3u) : 1u;
        if ((stage.x & 0x000F000Fu) != 0x000F000Fu || (stage.y & 0x0000700Fu) != 0u || (stage.z & 0x000F000Fu) != 0u ||
            color_scale != 1u || alpha_scale != 1u) {
            sources[14] = half4(fs.const_color[i]);
            // The first stage has nothing before it: its third source stands in
            const uint first = 15u;
            uint3 color_from = uint3(stage.x & 15u, stage.x >> 4u & 15u, stage.x >> 8u & 15u);
            uint3 alpha_from = uint3(stage.x >> 16u & 15u, stage.x >> 20u & 15u, stage.x >> 24u & 15u);
            if (i == 0u) {
                color_from = select(color_from, uint3(color_from.z), color_from == first);
                alpha_from = select(alpha_from, uint3(alpha_from.z), alpha_from == first);
            }
            const half3 c1 = ColorModifier(stage.y & 15u, sources[color_from.x]);
            const half3 c2 = ColorModifier(stage.y >> 4u & 15u, sources[color_from.y]);
            const half3 c3 = ColorModifier(stage.y >> 8u & 15u, sources[color_from.z]);
            const uint color_op = stage.z & 15u;
            half4 made;
            made.rgb = clamp(CombineColor(color_op, c1, c2, c3), 0.0h, 1.0h);
            if (color_op == 7u) {
                made.a = made.r;
            } else {
                const half a1 = AlphaModifier(stage.y >> 12u & 7u, sources[alpha_from.x]);
                const half a2 = AlphaModifier(stage.y >> 16u & 7u, sources[alpha_from.y]);
                const half a3 = AlphaModifier(stage.y >> 20u & 7u, sources[alpha_from.z]);
                made.a = clamp(CombineAlpha(stage.z >> 16u & 15u, a1, a2, a3), 0.0h, 1.0h);
            }
            made = Round(made);
            const half4 scale = half4(half3(half(color_scale)), half(alpha_scale));
            sources[15] = clamp(made * scale, 0.0h, 1.0h);
        }
        sources[13] = next_buffer;
        if (i < 4u) {
            if ((flags >> i & 1u) != 0u) {
                next_buffer.rgb = sources[15].rgb;
            }
            if ((flags >> (i + 4u) & 1u) != 0u) {
                next_buffer.a = sources[15].a;
            }
        }
    }
    float4 color = float4(sources[15]);

    const int alpha = int(color.a * 255.0f);
    bool passes;
    switch (cfg.alpha_func) {
    case 0u: passes = false; break;
    case 1u: passes = true; break;
    case 2u: passes = alpha == fs.alphatest_ref; break;
    case 3u: passes = alpha != fs.alphatest_ref; break;
    case 4u: passes = alpha < fs.alphatest_ref; break;
    case 5u: passes = alpha <= fs.alphatest_ref; break;
    case 6u: passes = alpha > fs.alphatest_ref; break;
    default: passes = alpha >= fs.alphatest_ref; break;
    }
    if (!passes) {
        discard_fragment();
    }

    if ((flags & FOG) != 0u) {
        const float index = ((flags & FOG_FLIP) != 0u ? 1.0f - depth : depth) * 128.0f;
        const float entry = clamp(floor(index), 0.0f, 127.0f);
        const float2 values = float2(lut_lf[int(entry) + fs.fog_lut_offset]);
        const float factor = clamp(values.x + values.y * (index - entry), 0.0f, 1.0f);
        color.rgb = float3(mix(half3(fs.fog_color), half3(color.rgb), half(factor)));
    }
    result.color = float4(Round(half4(color)));
    return result;
}

fragment float4 fs_universal(FSInput in [[stage_in]], constant FSUniforms& fs [[buffer(0)]], const device lut_t* lut_lf [[buffer(1)]],
                             constant UniversalConfig& cfg [[buffer(4)]],
                             texture2d<float> tex0 [[texture(0)]], texture2d<float> tex1 [[texture(6)]], texture2d<float> tex2 [[texture(7)]],
                             sampler samp0 [[sampler(0)]], sampler samp1 [[sampler(1)]], sampler samp2 [[sampler(2)]]) {
    return Run(in, fs, cfg, lut_lf, tex0, tex1, tex2, samp0, samp1, samp2).color;
}

struct DepthOutput {
    float4 color [[color(0)]];
    float depth [[depth(any)]];
};

fragment DepthOutput fs_universal_depth(FSInput in [[stage_in]], constant FSUniforms& fs [[buffer(0)]], const device lut_t* lut_lf [[buffer(1)]],
                                        constant UniversalConfig& cfg [[buffer(4)]],
                                        texture2d<float> tex0 [[texture(0)]], texture2d<float> tex1 [[texture(6)]], texture2d<float> tex2 [[texture(7)]],
                                        sampler samp0 [[sampler(0)]], sampler samp1 [[sampler(1)]], sampler samp2 [[sampler(2)]]) {
    const Result result = Run(in, fs, cfg, lut_lf, tex0, tex1, tex2, samp0, samp1, samp2);
    return DepthOutput{result.color, result.depth};
}
)";

} // Anonymous namespace

std::optional<UniversalDraw> MakeUniversalDraw(const FSConfig& original, const UserConfig& user, const Profile& profile, const MetalFSConfig& metal) {
    using TextureType = Pica::TexturingRegs::TextureConfig::TextureType;
    using Stage = Pica::TexturingRegs::TevStageConfig;
    using FogMode = Pica::TexturingRegs::FogMode;
    using ScissorMode = Pica::RasterizerRegs::ScissorMode;

    FSConfig config = original;
    config.ApplyProfile(profile);
    const auto& framebuffer = config.framebuffer;
    const auto& texture = config.texture;
    if (framebuffer.shadow_rendering || framebuffer.logic_op != Pica::FramebufferRegs::LogicOp::Copy || framebuffer.requested_rgb_blend.RequiresMinMaxEmulation() ||
        framebuffer.requested_alpha_blend.RequiresMinMaxEmulation() || user.use_custom_normal || texture.fog_mode == FogMode::Gas) {
        return std::nullopt;
    }

    UniversalDraw draw{};
    u32 used = 0;
    for (u32 index = 0; index < 6; index++) {
        const auto& raw = texture.tev_stages[index];
        const Stage stage = raw;
        draw.config.stages[index] = {raw.sources_raw, raw.modifiers_raw, raw.ops_raw, raw.scales_raw};
        // Only what the operations read counts: games leave anything in the rest
        const auto count = [&](Stage::Operation operation, Stage::Source a, Stage::Source b, Stage::Source c) {
            using Operation = Stage::Operation;
            const u32 inputs = operation == Operation::Replace ? 1
                : operation == Operation::Lerp || operation == Operation::MultiplyThenAdd || operation == Operation::AddThenMultiply ? 3
                                                                                                                                      : 2;
            const std::array<Stage::Source, 3> sources{a, b, c};
            for (u32 i = 0; i < inputs; i++) {
                // (the first stage reads its third source instead of the stage before it)
                used |= 1u << static_cast<u32>(index == 0 && sources[i] == Stage::Source::Previous ? c : sources[i]);
            }
        };
        count(stage.color_op, stage.color_source1, stage.color_source2, stage.color_source3);
        if (stage.color_op != Stage::Operation::Dot3_RGBA) {
            count(stage.alpha_op, stage.alpha_source1, stage.alpha_source2, stage.alpha_source3);
        }
    }
    const auto uses = [used](Stage::Source source) { return (used >> static_cast<u32>(source) & 1u) != 0; };
    // The lighting is often on for draws that don't look at it
    if (config.lighting.enable && (uses(Stage::Source::PrimaryFragmentColor) || uses(Stage::Source::SecondaryFragmentColor))) {
        return std::nullopt;
    }
    if (config.proctex.enable && uses(Stage::Source::Texture3)) {
        return std::nullopt;
    }

    u32 flags = texture.combiner_buffer_input;
    const auto type0 = texture.texture0_type.Value();
    if (uses(Stage::Source::Texture0) && type0 != TextureType::Disabled) {
        if (type0 == TextureType::Projection2D) {
            flags |= PROJECTION;
        } else if (type0 != TextureType::Texture2D) {
            return std::nullopt;
        }
        flags |= TEXTURE0;
    }
    flags |= uses(Stage::Source::Texture1) ? TEXTURE0 << 1 : 0;
    flags |= uses(Stage::Source::Texture2) ? TEXTURE0 << 2 : 0;
    flags |= texture.texture2_use_coord1 ? TEXTURE2_COORD1 : 0;
    if (texture.fog_mode == FogMode::Fog) {
        flags |= FOG | (texture.fog_flip ? FOG_FLIP : 0);
    }
    const bool w_buffer = framebuffer.depthmap_enable == Pica::RasterizerRegs::DepthBuffering::WBuffering;
    if (metal.vertex_depth) {
        flags |= DEPTH_FROM_POSITION;
    } else if (metal.has_depth_attachment && metal.conservative_w_depth != 0 && w_buffer) {
        flags |= DEPTH_FROM_W | (metal.conservative_w_depth == 1 ? 0 : DEPTH_GREATER);
    } else if (w_buffer) {
        flags |= W_BUFFER;
    }
    const auto scissor = framebuffer.scissor_test_mode.Value();
    if (scissor == ScissorMode::Include && !metal.hardware_scissor) {
        flags |= SCISSOR_INSIDE;
    } else if (scissor != ScissorMode::Include && scissor != ScissorMode::Disabled) {
        flags |= SCISSOR_OUTSIDE;
    }
    draw.config.flags = flags;
    draw.config.alpha_func = static_cast<u32>(framebuffer.alpha_test_func.Value());
    for (u32 unit = 0; unit < 3; unit++) {
        draw.config.border |= (texture.texture_border_color[unit].enable_s ? 1u : 0u) << (2 * unit);
        draw.config.border |= (texture.texture_border_color[unit].enable_t ? 2u : 0u) << (2 * unit);
    }
    draw.writes_depth = metal.has_depth_attachment && !metal.vertex_depth;
    return draw;
}

std::string GenerateUniversalFragmentShader(bool half_luts, bool half_interpolants, bool hardware_lod) {
    std::string out = "#include <metal_stdlib>\nusing namespace metal;\n";
    out += half_luts ? "typedef half2 lut_t;\n" : "typedef float2 lut_t;\n";
    out += half_interpolants ? "typedef half4 interp_color_t;\n" : "typedef float4 interp_color_t;\n";
    if (hardware_lod) {
        out += "#define HARDWARE_LOD 1\n";
    }
    const auto constant = [&](std::string_view name, u32 value) { out += fmt::format("constant uint {} = {}u;\n", name, value); };
    constant("TEXTURE2_COORD1", TEXTURE2_COORD1);
    constant("FOG", FOG);
    constant("FOG_FLIP", FOG_FLIP);
    constant("W_BUFFER", W_BUFFER);
    constant("DEPTH_FROM_POSITION", DEPTH_FROM_POSITION);
    constant("DEPTH_FROM_W", DEPTH_FROM_W);
    constant("DEPTH_GREATER", DEPTH_GREATER);
    constant("PROJECTION", PROJECTION);
    constant("SCISSOR_OUTSIDE", SCISSOR_OUTSIDE);
    constant("SCISSOR_INSIDE", SCISSOR_INSIDE);
    constant("TEXTURE0", TEXTURE0);
    constant("TEXTURE1", TEXTURE0 << 1);
    constant("TEXTURE2", TEXTURE0 << 2);
    out += Source;
    return out;
}

} // namespace Pica::Shader::Generator::MSL

// Random 3DS materials: the shader made for each and what the universal one gets, for universal_shader.mm (HANDOFF 2.34)
#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <random>
#include "video_core/pica/regs_internal.h"
#include "video_core/shader/generator/msl_universal_shader.h"
#include "video_core/shader/generator/shader_uniforms.h"
using namespace Pica; using namespace Pica::Shader::Generator;
int main(int argc, char** argv) {
    const std::string dir = argv[1]; const int count = atoi(argv[2]); std::mt19937 r(atoi(argv[3]));
    auto pick = [&](int n) { return static_cast<unsigned>(r() % n); };
    auto unit = [&] { return (r() % 256) / 255.0f; };
    Shader::Profile profile{}; profile.has_separable_shaders = profile.has_clip_planes = profile.is_metal = true;
    auto write = [&](const std::string& n, const void* p, size_t s) { std::ofstream(dir + "/" + n, std::ios::binary).write((const char*)p, s); };
    const std::string t = MSL::GenerateTrivialVertexShader(true, true), u = MSL::GenerateUniversalFragmentShader(true, true, false);
    write("trivial.metal", t.data(), t.size()); write("universal.metal", u.data(), u.size());
    int made = 0, refused = 0;
    while (made < count) {
        auto regs = std::make_unique<RegsInternal>(); std::memset((void*)regs.get(), 0, sizeof(RegsInternal));
        auto& tex = regs->texturing; auto& fb = regs->framebuffer;
        TexturingRegs::TevStageConfig* stages[6] = {&tex.tev_stage0, &tex.tev_stage1, &tex.tev_stage2, &tex.tev_stage3, &tex.tev_stage4, &tex.tev_stage5};
        const unsigned src[] = {0, 1, 2, 3, 4, 5, 6, 13, 14, 15, 15, 3, 0}, cm[] = {0, 1, 2, 3, 4, 5, 8, 9, 12, 13};
        const bool easy = pick(3) == 0;
        for (int i = 0; i < 6; i++) {
            auto& s = *stages[i];
            if ((easy && i > 1) || pick(3) == 0) { s.sources_raw = 0x000F000F; s.modifiers_raw = s.ops_raw = s.scales_raw = 0; if (pick(2)) s.scales_raw = 3; continue; }
            s.sources_raw = src[pick(13)] | src[pick(13)] << 4 | src[pick(13)] << 8 | src[pick(13)] << 16 | src[pick(13)] << 20 | src[pick(13)] << 24;
            s.modifiers_raw = cm[pick(10)] | cm[pick(10)] << 4 | cm[pick(10)] << 8 | pick(8) << 12 | pick(8) << 16 | pick(8) << 20;
            unsigned a = pick(8); if (a > 5) a += 2;
            s.ops_raw = pick(10) | a << 16; s.scales_raw = pick(4) | pick(4) << 16;
        }
        tex.tev_combiner_buffer_input.update_mask_rgb.Assign(pick(16)); tex.tev_combiner_buffer_input.update_mask_a.Assign(pick(16));
        tex.main_config.texture2_use_coord1.Assign(pick(2));
        using TT = TexturingRegs::TextureConfig; const TT::TextureType types[] = {TT::Texture2D, TT::Texture2D, TT::Projection2D, TT::Disabled, TT::Texture2D};
        tex.texture0.type.Assign(types[pick(5)]);
        for (auto* c : {&tex.texture0, &tex.texture1, &tex.texture2}) { c->wrap_s.Assign(pick(4) ? TT::Repeat : TT::ClampToBorder); c->wrap_t.Assign(pick(4) ? TT::Repeat : TT::ClampToBorder); }
        if (pick(4) == 0) tex.fog_mode.Assign(TexturingRegs::FogMode::Fog); tex.fog_flip.Assign(pick(2));
        regs->lighting.disable.Assign(pick(4) != 0);
        fb.output_merger.alphablend_enable.Assign(1); // (no logic operation)
        fb.output_merger.alpha_test.enable.Assign(pick(2)); fb.output_merger.alpha_test.func.Assign(static_cast<FramebufferRegs::CompareFunc>(1 + pick(7)));
        const unsigned sm = pick(4); regs->rasterizer.scissor_test.mode.Assign(static_cast<RasterizerRegs::ScissorMode>(sm == 2 ? 0 : sm));
        regs->rasterizer.depthmap_enable.Assign(pick(2) ? RasterizerRegs::DepthBuffering::WBuffering : RasterizerRegs::DepthBuffering::ZBuffering);
        MSL::MetalFSConfig m{}; m.has_depth_attachment = pick(3) != 0; const bool w = regs->rasterizer.depthmap_enable == RasterizerRegs::DepthBuffering::WBuffering;
        m.vertex_depth = m.has_depth_attachment && !w; m.conservative_w_depth = m.has_depth_attachment && w ? pick(3) : 0;
        m.fast_color = m.half_luts = m.half_interpolants = m.fast_lighting = m.hardware_scissor = true;
        const Shader::FSConfig config{*regs}; Shader::UserConfig user{};
        const auto draw = MSL::MakeUniversalDraw(config, user, profile, m);
        if (!draw) { refused++; continue; }
        const std::string s = MSL::GenerateFragmentShader(config, user, profile, m);
        FSUniformData d{}; std::memset((void*)&d, 0, sizeof d);
        d.framebuffer_scale = 1; d.alphatest_ref = pick(256); d.depth_scale = -1; d.depth_offset = 0;
        d.scissor_x1 = 8; d.scissor_y1 = 8; d.scissor_x2 = 48; d.scissor_y2 = 40; d.fog_lut_offset = 16;
        d.fog_color = {unit(), unit(), unit()}; for (auto& c : d.const_color) c = {unit(), unit(), unit(), unit()};
        d.tev_combiner_buffer_color = {unit(), unit(), unit(), unit()}; for (auto& c : d.tex_border_color) c = {unit(), unit(), unit(), unit()};
        d.tex_lod_bias = {0, 0, 0};
        char n[32]; snprintf(n, sizeof n, "%04d", made++);
        write(std::string(n) + ".metal", s.data(), s.size());
        std::vector<char> b(sizeof d + sizeof(MSL::UniversalConfig) + 12);
        std::memcpy(b.data(), &d, sizeof d); std::memcpy(b.data() + sizeof d, &draw->config, sizeof draw->config);
        const unsigned extra[3] = {draw->writes_depth, m.has_depth_attachment, m.vertex_depth ? 1u : m.conservative_w_depth ? 2u : 0u};
        std::memcpy(b.data() + sizeof d + sizeof draw->config, extra, 12); write(std::string(n) + ".bin", b.data(), b.size());
    }
    printf("%d configurations, %d refused; uniforms %zu, config %zu\n", made, refused, sizeof(FSUniformData), sizeof(MSL::UniversalConfig));
}

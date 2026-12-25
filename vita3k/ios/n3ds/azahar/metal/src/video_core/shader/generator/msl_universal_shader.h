// Copyright 2026 Hinoki
// Licensed under GPLv3 or any later version
// Refer to the LICENSE.txt file included.

#pragma once

#include <array>
#include <optional>
#include <string>
#include "common/common_types.h"
#include "video_core/shader/generator/msl_shader_gen.h"

/**
 * The universal fragment shader: one program that reads the texture combiners from a buffer instead of being
 * made for them. The program made for a draw takes Metal 50 to 100 ms the first time. Until it is there the
 * draw used to wait (small ones: the game stood still) or to be left out (big ones: parts missing). This one
 * is built before the game starts and draws them meanwhile.
 *
 * It covers what most first draws use: no fragment lighting, shadows, procedural or cube textures, logic
 * operations or emulated min/max blending. Kept out of msl_shader_gen.cpp on purpose: a change there throws
 * the players' shader caches away (METAL_SHADER_SOURCE_HASH), and this program is identified by its source.
 */
namespace Pica::Shader::Generator::MSL {

constexpr u32 FS_BUFFER_UNIVERSAL = 4;
constexpr const char* FS_UNIVERSAL_ENTRY_POINT = "fs_universal";
/// The same with a [[depth]] output
constexpr const char* FS_UNIVERSAL_DEPTH_ENTRY_POINT = "fs_universal_depth";

/// Must match UniversalConfig in the MSL
struct UniversalConfig {
    std::array<std::array<u32, 4>, 6> stages; ///< sources, modifiers, operations and scales as the PICA has them
    u32 flags;
    u32 alpha_func;
    u32 border; ///< bit 2 * unit: outside in s, 2 * unit + 1: outside in t
    u32 pad;
};
static_assert(sizeof(UniversalConfig) == 112);

struct UniversalDraw {
    UniversalConfig config;
    bool writes_depth; ///< which of the two entry points
};

/// What the universal shader needs for this draw, or nothing when it can't draw it
std::optional<UniversalDraw> MakeUniversalDraw(const FSConfig& config, const UserConfig& user, const Profile& profile, const MetalFSConfig& metal);

std::string GenerateUniversalFragmentShader(bool half_luts, bool half_interpolants, bool hardware_lod);

} // namespace Pica::Shader::Generator::MSL

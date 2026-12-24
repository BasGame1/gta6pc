#pragma once

#include <cstddef>
#include <cstdint>

namespace leonida::amd {

inline constexpr std::uint32_t kAmdVendorId = 0x1002;
inline constexpr std::uint32_t kNvidiaVendorId = 0x10DE;
inline constexpr std::uint64_t kRadvGpuVmAddrMask = 0x0000FFFFFFFFFFFFULL;

// True when the Vulkan physical device vendor is AMD (PCI ID 0x1002).
bool is_amd_vendor(std::uint32_t vendor_id);

// True when NVIDIA-only driver workarounds (e.g. NV raw access chain / NVVM paths) must be skipped.
bool should_skip_nvidia_workarounds(std::uint32_t vendor_id);

// Normalizes RADV sign-extended 48-bit GPUVM fault addresses (e.g. 0xffff_8003_...) to canonical 48-bit.
// Derived from third_party/PengVIn/crates/pengvin-vk/src/vk/context.rs.
std::uint64_t normalize_radv_fault_address(std::uint64_t address);

// True when third_party/PengVIn was present at configure time and its AMD patches/extensions were copied.
bool has_pengvin_amd_patches();

// Null-terminated list of AMD Vulkan device extensions extracted from third_party/PengVIn
// (e.g. VK_AMD_buffer_marker, VK_AMD_anti_lag). Returns an empty span when submodule is absent.
const char* const* preferred_amd_extensions(std::size_t* out_count);

// Number of non-NVIDIA patch files copied from third_party/PengVIn/patches/ into runtime/amd/generated/patches/.
std::size_t copied_patch_count();

}  // namespace leonida::amd

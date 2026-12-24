#include "amd_compat.h"

#if defined(LEONIDA_HAS_PENGVIN_AMD) && LEONIDA_HAS_PENGVIN_AMD
#include "pengvin_amd_extracted.h"
#endif

namespace leonida::amd {

bool is_amd_vendor(std::uint32_t vendor_id) {
    return vendor_id == kAmdVendorId;
}

bool should_skip_nvidia_workarounds(std::uint32_t vendor_id) {
    return vendor_id == kAmdVendorId;
}

std::uint64_t normalize_radv_fault_address(std::uint64_t address) {
    // RADV sign-extends 48-bit GPUVM fault addresses into bits 48..63.
    if ((address & ~kRadvGpuVmAddrMask) == 0xFFFF000000000000ULL) {
        return address & kRadvGpuVmAddrMask;
    }
    return address;
}

bool has_pengvin_amd_patches() {
#if defined(LEONIDA_HAS_PENGVIN_AMD) && LEONIDA_HAS_PENGVIN_AMD
    return kPengvinPatchCount > 0;
#else
    return false;
#endif
}

const char* const* preferred_amd_extensions(std::size_t* out_count) {
#if defined(LEONIDA_HAS_PENGVIN_AMD) && LEONIDA_HAS_PENGVIN_AMD
    if (out_count) *out_count = kPengvinAmdExtensionCount;
    return kPengvinAmdExtensions;
#else
    if (out_count) *out_count = 0;
    return nullptr;
#endif
}

std::size_t copied_patch_count() {
#if defined(LEONIDA_HAS_PENGVIN_AMD) && LEONIDA_HAS_PENGVIN_AMD
    return kPengvinPatchCount;
#else
    return 0;
#endif
}

}  // namespace leonida::amd

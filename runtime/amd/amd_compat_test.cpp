#include "amd_compat.h"

#include <cassert>
#include <cstdio>
#include <cstring>

int main() {
    using namespace leonida::amd;

    assert(is_amd_vendor(0x1002));
    assert(!is_amd_vendor(0x10DE));
    assert(should_skip_nvidia_workarounds(0x1002));
    assert(!should_skip_nvidia_workarounds(0x10DE));

    assert(normalize_radv_fault_address(0xFFFF800312345678ULL) == 0x0000800312345678ULL);
    assert(normalize_radv_fault_address(0x0000000312345678ULL) == 0x0000000312345678ULL);

    std::size_t ext_count = 0;
    const char* const* exts = preferred_amd_extensions(&ext_count);
    if (has_pengvin_amd_patches()) {
        assert(copied_patch_count() > 0);
        assert(ext_count > 0 && exts != nullptr);
        bool saw_buffer_marker = false;
        for (std::size_t i = 0; i < ext_count; ++i) {
            if (exts[i] && std::strcmp(exts[i], "VK_AMD_buffer_marker") == 0) saw_buffer_marker = true;
        }
        assert(saw_buffer_marker);
    } else {
        assert(copied_patch_count() == 0);
        assert(ext_count == 0);
    }

    std::printf("amd_compat_test: OK (pengvin=%d, patches=%zu, exts=%zu)\n",
                has_pengvin_amd_patches() ? 1 : 0, copied_patch_count(), ext_count);
    return 0;
}

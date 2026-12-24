#pragma once

// Memory-type policy for the D3D12 layer that depends only on VkPhysicalDeviceMemoryProperties, so it can be checked
// without a GPU (d3d12_state_map_test) on the heap layouts real cards report.

#ifndef VK_NO_PROTOTYPES
#define VK_NO_PROTOTYPES
#endif
#include <vulkan/vulkan.h>

#include <algorithm>
#include <cstdint>
#include <vector>

namespace leonida {

// Without Resizable BAR the CPU sees at most a 256 MiB window of VRAM: the DEVICE_LOCAL | HOST_VISIBLE type sits in a
// heap of that size or smaller (256 MiB on AMD and on RADV, 214 MiB on an RTX 3090 with driver 616.56). Anything
// larger is Resizable BAR (or Smart Access Memory), or a GPU whose memory is all device-local and host-visible.
inline constexpr VkDeviceSize kBarWindowBytes = VkDeviceSize(256) << 20;

// True when the device has DEVICE_LOCAL | HOST_VISIBLE | HOST_COHERENT memory in a device-local heap larger than
// the 256 MiB BAR window (D3D-96): then CPU-written memory that the GPU reads, such as an upload heap, can live in
// VRAM without exhausting a small window that every such allocation would share.
inline bool resizable_bar(const VkPhysicalDeviceMemoryProperties& memory) {
    constexpr VkMemoryPropertyFlags wanted = VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT |
                                             VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT |
                                             VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
    for (std::uint32_t i = 0; i < memory.memoryTypeCount && i < VK_MAX_MEMORY_TYPES; ++i) {
        const VkMemoryType& type = memory.memoryTypes[i];
        if ((type.propertyFlags & wanted) != wanted || type.heapIndex >= memory.memoryHeapCount) continue;
        const VkMemoryHeap& heap = memory.memoryHeaps[type.heapIndex];
        if ((heap.flags & VK_MEMORY_HEAP_DEVICE_LOCAL_BIT) && heap.size > kBarWindowBytes) return true;
    }
    return false;
}

// The memory types to try for an allocation of `size` bytes, best first: those with `required | preferred`, then
// those with only `required`. A type whose heap is smaller than the allocation is left out, as the allocation would
// break VUID-vkAllocateMemory-pAllocateInfo-01713 (some drivers still return VK_SUCCESS). Without Resizable BAR the
// heap of DEVICE_LOCAL | HOST_VISIBLE memory is typically 256 MiB or less, so a larger host-visible allocation falls
// through to system memory. A heap that is big enough but already partly used is left to the driver: a failed
// vkAllocateMemory moves on to the next type.
inline std::vector<std::uint32_t> memory_type_order(const VkPhysicalDeviceMemoryProperties& memory,
                                                    std::uint32_t type_bits, VkMemoryPropertyFlags required,
                                                    VkMemoryPropertyFlags preferred, VkDeviceSize size) {
    std::vector<std::uint32_t> order;
    for (const VkMemoryPropertyFlags flags : {required | preferred, required}) {
        for (std::uint32_t i = 0; i < memory.memoryTypeCount && i < VK_MAX_MEMORY_TYPES; ++i) {
            const VkMemoryType& type = memory.memoryTypes[i];
            if (!(type_bits & (1u << i)) || (type.propertyFlags & flags) != flags) continue;
            if (type.heapIndex >= memory.memoryHeapCount || memory.memoryHeaps[type.heapIndex].size < size) continue;
            if (std::find(order.begin(), order.end(), i) == order.end()) order.push_back(i);
        }
    }
    return order;
}

// The size of the blocks that textures share (image_memory.h): 64 MiB, or a sixteenth of a small heap, such as the BAR
// window of a GPU without Resizable BAR. A texture larger than an eighth of a block has its own allocation.
inline VkDeviceSize image_block_bytes(VkDeviceSize heap) {
    return std::min<VkDeviceSize>(VkDeviceSize(64) << 20, heap / 16) & ~VkDeviceSize(0xffff);
}

// D3D-299: true when an allocation that preferred DEVICE_LOCAL without needing host access (a texture, a default-heap
// buffer outside the arena) got a type without it, so the GPU now reads it from system memory. A host-visible
// allocation (the arena, an upload heap) in system memory is the memory type policy without Resizable BAR, not this.
inline bool spilled_to_host(VkMemoryPropertyFlags required, VkMemoryPropertyFlags preferred,
                            VkMemoryPropertyFlags chosen) {
    return (preferred & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT) && !(required & VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT) &&
           !(chosen & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT);
}

// True when `type_index` is on a DEVICE_LOCAL heap whose VK_EXT_memory_budget has fewer than `size` bytes remaining
// (usage + size > budget), and another candidate in `order` lives outside DEVICE_LOCAL so fallback is possible.
// Prevents calling vkAllocateMemory on an over-budget VRAM heap (NVIDIA 620.x under Wine can SIGSEGV instead of
// returning VK_ERROR_OUT_OF_DEVICE_MEMORY when VRAM is tight).
inline bool skip_over_budget_device_local(const VkPhysicalDeviceMemoryProperties& memory,
                                          const VkPhysicalDeviceMemoryBudgetPropertiesEXT& budget,
                                          std::uint32_t type_index, VkDeviceSize size,
                                          const std::vector<std::uint32_t>& order) {
    if (type_index >= memory.memoryTypeCount || type_index >= VK_MAX_MEMORY_TYPES) return false;
    const VkMemoryType& type = memory.memoryTypes[type_index];
    if (!(type.propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)) return false;
    if (type.heapIndex >= memory.memoryHeapCount || type.heapIndex >= VK_MAX_MEMORY_HEAPS) return false;
    const VkDeviceSize heap_budget = budget.heapBudget[type.heapIndex];
    if (heap_budget == 0) return false;
    const VkDeviceSize heap_usage = budget.heapUsage[type.heapIndex];
    if (heap_usage <= heap_budget && size <= heap_budget - heap_usage) return false;
    for (const std::uint32_t other : order) {
        if (other < memory.memoryTypeCount && other < VK_MAX_MEMORY_TYPES &&
            !(memory.memoryTypes[other].propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT))
            return true;
    }
    return false;
}

}  // namespace leonida

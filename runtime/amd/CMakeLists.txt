# Optional AMD compatibility library backed by third_party/PengVIn.
# Copies only AMD/non-NVIDIA patches (excludes patches/nvidia/*) and extracts
# VK_AMD_* extension names from PengVIn's Vulkan context at configure time.
# If third_party/PengVIn is missing, skips extraction without failing the build.

set(LEONIDA_PENGVIN_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/PengVIn")
set(LEONIDA_AMD_GEN_DIR "${CMAKE_CURRENT_SOURCE_DIR}/generated")
set(LEONIDA_AMD_PATCH_OUT_DIR "${LEONIDA_AMD_GEN_DIR}/patches")
set(LEONIDA_AMD_HEADER_OUT "${LEONIDA_AMD_GEN_DIR}/pengvin_amd_extracted.h")

set(LEONIDA_HAS_PENGVIN_AMD 0)

if(EXISTS "${LEONIDA_PENGVIN_DIR}/patches" AND EXISTS "${LEONIDA_PENGVIN_DIR}/crates/pengvin-vk/src/vk/context.rs")
  file(REMOVE_RECURSE "${LEONIDA_AMD_GEN_DIR}")
  file(MAKE_DIRECTORY "${LEONIDA_AMD_PATCH_OUT_DIR}")

  set(_pengvin_patches "")
  foreach(_single mesa.patch dlssg-amd-scalar-mma.patch)
    if(EXISTS "${LEONIDA_PENGVIN_DIR}/patches/${_single}")
      configure_file(
        "${LEONIDA_PENGVIN_DIR}/patches/${_single}"
        "${LEONIDA_AMD_PATCH_OUT_DIR}/${_single}"
        COPYONLY
      )
      list(APPEND _pengvin_patches "${_single}")
    endif()
  endforeach()

  foreach(_subdir upstream linux-pv)
    if(IS_DIRECTORY "${LEONIDA_PENGVIN_DIR}/patches/${_subdir}")
      file(GLOB _sub_patches RELATIVE "${LEONIDA_PENGVIN_DIR}/patches"
           "${LEONIDA_PENGVIN_DIR}/patches/${_subdir}/*.patch")
      if(_sub_patches)
        file(MAKE_DIRECTORY "${LEONIDA_AMD_PATCH_OUT_DIR}/${_subdir}")
        foreach(_rel IN LISTS _sub_patches)
          configure_file(
            "${LEONIDA_PENGVIN_DIR}/patches/${_rel}"
            "${LEONIDA_AMD_PATCH_OUT_DIR}/${_rel}"
            COPYONLY
          )
          list(APPEND _pengvin_patches "${_rel}")
        endforeach()
      endif()
    endif()
  endforeach()

  list(LENGTH _pengvin_patches _pengvin_patch_count)

  # Extract VK_AMD_* extension literals from PengVIn's Vulkan context.
  file(READ "${LEONIDA_PENGVIN_DIR}/crates/pengvin-vk/src/vk/context.rs" _pengvin_vk_ctx)
  string(REGEX MATCHALL "VK_AMD_[A-Za-z0-9_]+" _pengvin_amd_ext_raw "${_pengvin_vk_ctx}")
  if(_pengvin_amd_ext_raw)
    list(REMOVE_DUPLICATES _pengvin_amd_ext_raw)
    list(SORT _pengvin_amd_ext_raw)
  endif()

  set(_ext_entries "")
  set(_ext_count 0)
  foreach(_ext IN LISTS _pengvin_amd_ext_raw)
    string(APPEND _ext_entries "    \"${_ext}\",\n")
    math(EXPR _ext_count "${_ext_count} + 1")
  endforeach()
  if(_ext_count EQUAL 0)
    set(_ext_entries "    nullptr,\n")
  endif()

  file(WRITE "${LEONIDA_AMD_HEADER_OUT}"
"// Auto-generated from third_party/PengVIn at CMake configure time. Do not edit.
#pragma once
#include <cstddef>

namespace leonida::amd {

inline constexpr std::size_t kPengvinPatchCount = ${_pengvin_patch_count};
inline constexpr std::size_t kPengvinAmdExtensionCount = ${_ext_count};
inline constexpr const char* kPengvinAmdExtensions[] = {
${_ext_entries}};

}  // namespace leonida::amd
")

  set(LEONIDA_HAS_PENGVIN_AMD 1)
  message(STATUS "leonida_amd_compat: extracted ${_pengvin_patch_count} non-NVIDIA patch(es) and ${_ext_count} VK_AMD_* extension(s) from third_party/PengVIn")
else()
  message(STATUS "leonida_amd_compat: third_party/PengVIn not found; skipping AMD patch extraction")
endif()

add_library(leonida_amd_compat STATIC amd_compat.cpp)
target_include_directories(leonida_amd_compat PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}")
if(LEONIDA_HAS_PENGVIN_AMD)
  target_include_directories(leonida_amd_compat PRIVATE "${LEONIDA_AMD_GEN_DIR}")
  target_compile_definitions(leonida_amd_compat PRIVATE LEONIDA_HAS_PENGVIN_AMD=1)
else()
  target_compile_definitions(leonida_amd_compat PRIVATE LEONIDA_HAS_PENGVIN_AMD=0)
endif()
if(MSVC)
  target_compile_options(leonida_amd_compat PRIVATE /W4 /permissive- /utf-8)
endif()

if(BUILD_TESTING)
  add_executable(amd_compat_test amd_compat_test.cpp)
  target_link_libraries(amd_compat_test PRIVATE leonida_amd_compat)
  if(MSVC)
    target_compile_options(amd_compat_test PRIVATE /W4 /permissive- /EHsc /utf-8)
  endif()
  add_test(NAME amd_compat COMMAND amd_compat_test)
endif()

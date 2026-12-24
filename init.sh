#!/bin/bash

. scripts/helper.sh || { echo "Could not load helper, exiting" && exit 255; }

ROOT_DIR="$(pwd)"

# !! Hardcode the path to your game executable or folder here if you don't want to pass it as the 2nd argument
EXE_PATH=''
GAME_DIR="${GAME_DIR:-/path/to/GTA6.Xbox.v1.0.2.1}"
WORK_DIR="${WORK_DIR:-$HOME/Downloads/work}"
OUT_DIR="${OUT_DIR:-$WORK_DIR/out}"
ORIGIN="https://github.com/BasGame1/gta6pc.git"
NVD_ARGS="export DISPLAY=:0
export WINEPREFIX="$HOME/.local/share/leonida-wine"
export LEONIDA_D3D12=vulkan
export LEONIDA_VK_DEVICE=NVIDIA
export LEONIDA_ARENA_MB=2048
export LEONIDA_PIPELINE_CACHE_BYTES=4294967296
export LEONIDA_KBM_GTA=1
export LEONIDA_KEYBOARD_PAD=always
# export LEONIDA_TITLE_WATCHDOG=0
# export LEONIDA_TITLE_WATCHDOG_KICK=<trap_rva>,<kick_rva>
"
AMD_ARGS="export DISPLAY=:0
export WINEPREFIX=\"$HOME/.local/share/leonida-wine\"
export LEONIDA_D3D12=vulkan
export LEONIDA_VK_DEVICE=AMD
export LEONIDA_ARENA_MB=2048
export LEONIDA_PIPELINE_CACHE_BYTES=4294967296
export LEONIDA_KBM_GTA=1
export LEONIDA_KEYBOARD_PAD=always
"
GPU_TARGET=""

detect_gpu() {
   if [ -n "$GPU_TARGET" ]; then
      info "GPU target forced by flag: $GPU_TARGET"
      return 0
   fi
   local info_out=""
   if command -v lspci >/dev/null 2>&1; then
      info_out="$(lspci 2>/dev/null | grep -iE 'vga|3d|display' || true)"
   fi
   if [ -z "$info_out" ] && command -v vulkaninfo >/dev/null 2>&1; then
      info_out="$(vulkaninfo --summary 2>/dev/null | grep -iE 'vendorID|deviceName' || true)"
   fi
   if printf '%s\n' "$info_out" | grep -iqE 'nvidia|10de|geforce'; then
      GPU_TARGET="nvidia"
   elif printf '%s\n' "$info_out" | grep -iqE 'amd|radeon|1002|advanced micro devices'; then
      GPU_TARGET="amd"
   else
      info "Could not detect GPU vendor; defaulting to nvidia (use -a for AMD, -n for NVIDIA)."
      GPU_TARGET="nvidia"
   fi
   info "Detected GPU target: $GPU_TARGET"
}

select_gpu_args() {
   detect_gpu
   if [ "$GPU_TARGET" = "amd" ]; then
      ARGS="$AMD_ARGS"
   else
      ARGS="$NVD_ARGS"
   fi
}

# Default is nvidia, overridden by detect_gpu / -a / -n
ARGS="$NVD_ARGS"



help_menu() {
   printc "---HELP MENU---"
   printc "USAGE: ./init.sh [-a|-n] [-i|-c|-u|-b|-p|-h] [exe_path|portable_target]"
   printc "-a, --amd      Force AMD path (experimental Linux PengVIn submodule)"
   printc "-n, --nvidia   Force NVIDIA path (skip GPU auto-detection)"
   printc "-i, -c         Compiles the runtime and files (install)"
   printc "-b             Boots the game (uses 2nd arg if provided, otherwise hardcoded EXE_PATH)"
   printc "-p, --portable Packs portable zip(s) in out/ (linux-nvidia, linux-amd, windows, all)"
   printc "-u             Updates the project to the latest version"
   printc "-h             Shows this menu"
   printc "In case no arg is provided, it will update, try to install and boot"
   exit 0
}

if_installed() {
   [ -f "$ROOT_DIR/logs/installed" ]
   return $?
}

mark_installed() {
   mkdir -p "$ROOT_DIR/logs"
   touch "$ROOT_DIR/logs/installed"
}

check_deps() {
   local missing=()
   local cmd
   for cmd in git python3 cmake ninja clang-cl lld-link dotnet; do
      if ! command -v "$cmd" >/dev/null 2>&1; then
         missing+=("$cmd")
      fi
   done
   if (( ${#missing[@]} > 0 )); then
      error "Missing required tools: ${missing[*]}"
      exit 1
   fi
}

compile_rt() {
   local game_dir="${1:-$GAME_DIR}"
   select_gpu_args
   printc "Compiling the runtime and files ($GPU_TARGET)"
   if [ "$GPU_TARGET" = "amd" ]; then
      if [ "$(uname -s)" != "Linux" ]; then
         error "Experimental AMD build (third_party/PengVIn) is Linux-only."
         exit 1
      fi
      if [ -r /proc/cpuinfo ] && ! grep -qw avx2 /proc/cpuinfo; then
         error "CPU lacks AVX2 support (required by PengVIn)."
         exit 1
      fi
      local missing=()
      local cmd
      for cmd in git curl cargo cc glslangValidator; do
         command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
      done
      if (( ${#missing[@]} > 0 )); then
         error "Missing required tools for AMD build: ${missing[*]}"
         exit 1
      fi
      info "AMD target selected: updating and building third_party/PengVIn (experimental)"
      git submodule update --init --recursive third_party/PengVIn
      if [ -f "$ROOT_DIR/third_party/PengVIn/install.sh" ]; then
         chmod +x "$ROOT_DIR/third_party/PengVIn/install.sh"
         (cd "$ROOT_DIR/third_party/PengVIn" && ./install.sh)
         mark_installed
         success "Experimental AMD (PengVIn) install completed"
         return 0
      fi
      error "third_party/PengVIn/install.sh not found"
      exit 1
   fi
   check_deps
   git submodule update --init --recursive
   cmake -S runtime -B runtime/build/linux -G Ninja -DLEONIDA_VULKAN_HEADERS_FETCH=ON
   cmake --build runtime/build/linux --target vk_pipeline_check -j"$(nproc)"
   dotnet build tools/rpf9dump/rpf9dump.csproj -c Release
   cmake -S runtime -B runtime/build/windows -G Ninja -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=clang-cl -DCMAKE_CXX_COMPILER=clang-cl -DCMAKE_LINKER=lld-link -DCMAKE_BUILD_TYPE=RelWithDebInfo -DXWIN_SDK="$HOME/.local/share/xwin-sdk"
   cmake --build runtime/build/windows --target gta6rt gta6rt_tls_host -j"$(nproc)"
   if [ -d "$game_dir" ]; then
      mkdir -p "$WORK_DIR" "$OUT_DIR"
      python3 -I make_game.py --game "$game_dir" --work "$WORK_DIR" --out "$OUT_DIR" --runtime-build runtime/build/windows --with-extension
      python3 -I tools/build_victory_extension.py --out "$OUT_DIR"
   else
      info "Game directory '$game_dir' not set/found; skipping make_game.py (set GAME_DIR or pass path to -i)."
   fi
   mark_installed
   success "Install completed"
}

boot() {
   select_gpu_args
   if [ -n "${1:-}" ]; then
      EXE_PATH="$1"
   else
      info "No exe path provided, using hardcoded one"
   fi
   if [ -z "$EXE_PATH" ] || [ ! -f "$EXE_PATH" ]; then
      error "The path to the executable is not valid, check again"
      exit 1
   fi
   if [ ! -x "$OUT_DIR/gta6rt.sh" ]; then
      error "Launcher '$OUT_DIR/gta6rt.sh' not found. Run ./init.sh -i <game_dir> first."
      exit 1
   fi
   info "Booting GTA VI using: $EXE_PATH"
   eval "$ARGS"
   "$OUT_DIR/gta6rt.sh" "$EXE_PATH" &
}

package_one_portable() {
   local target="$1"
   local win_build="$ROOT_DIR/runtime/build-windows"
   local linux_build="$ROOT_DIR/runtime/build"
   local stage="$ROOT_DIR/out/portable/$target"
   local archive="$ROOT_DIR/out/portable-$target.zip"

   rm -rf "$stage" "$archive"
   mkdir -p "$stage"
   cp "$win_build/gta6rt.exe" "$win_build/gta6rt_tls_host.dll" "$stage/"

   case "$target" in
      linux-nvidia|linux-amd)
         local vk_dev="NVIDIA"
         if [ "$target" = "linux-amd" ]; then
            vk_dev="AMD"
            if [ -d "$ROOT_DIR/runtime/amd/generated" ]; then
               mkdir -p "$stage/amd"
               cp -r "$ROOT_DIR/runtime/amd/generated" "$stage/amd/"
               [ -f "$win_build/amd/leonida_amd_compat.lib" ] && cp "$win_build/amd/leonida_amd_compat.lib" "$stage/amd/"
               [ -f "$linux_build/amd/libleonida_amd_compat.a" ] && cp "$linux_build/amd/libleonida_amd_compat.a" "$stage/amd/"
               [ -f "$linux_build/amd/amd_compat_test" ] && cp "$linux_build/amd/amd_compat_test" "$stage/amd/"
            fi
         fi
         cat > "$stage/run.sh" <<EOF
#!/bin/bash
set -euo pipefail
DIR="\$(cd "\$(dirname "\$0")" && pwd)"
GAME_EXE="\${1:-}"
if [ -z "\$GAME_EXE" ]; then
   for f in "\$DIR"/*.exe; do
      [ -e "\$f" ] || continue
      [ "\$(basename "\$f")" = "gta6rt.exe" ] && continue
      GAME_EXE="\$f"
      break
   done
fi
if [ -z "\$GAME_EXE" ] || [ ! -f "\$GAME_EXE" ]; then
   echo "Usage: ./run.sh [path/to/game.exe] (or place the game .exe next to this script)" >&2
   exit 1
fi
export DISPLAY="\${DISPLAY:-:0}"
export WINEPREFIX="\${WINEPREFIX:-\$DIR/wineprefix}"
export LEONIDA_D3D12=vulkan
export LEONIDA_VK_DEVICE=$vk_dev
export LEONIDA_ARENA_MB="\${LEONIDA_ARENA_MB:-2048}"
export LEONIDA_PIPELINE_CACHE_BYTES="\${LEONIDA_PIPELINE_CACHE_BYTES:-4294967296}"
export LEONIDA_KBM_GTA="\${LEONIDA_KBM_GTA:-1}"
export LEONIDA_KEYBOARD_PAD="\${LEONIDA_KEYBOARD_PAD:-always}"
exec wine "\$DIR/gta6rt.exe" "\$GAME_EXE"
EOF
         chmod +x "$stage/run.sh"
         ;;
      windows)
         cat > "$stage/run.bat" <<'EOF'
@echo off
setlocal
set "DIR=%~dp0"
set "GAME_EXE=%~1"
if "%GAME_EXE%"=="" (
   for %%F in ("%DIR%*.exe") do (
      if /I not "%%~nxF"=="gta6rt.exe" if "%GAME_EXE%"=="" set "GAME_EXE=%%~fF"
   )
)
if "%GAME_EXE%"=="" (
   echo Usage: run.bat [path\to\game.exe] (or place the game .exe next to this script)
   exit /b 1
)
set "LEONIDA_D3D12=vulkan"
if not defined LEONIDA_VK_DEVICE set "LEONIDA_VK_DEVICE=NVIDIA"
if not defined LEONIDA_ARENA_MB set "LEONIDA_ARENA_MB=2048"
if not defined LEONIDA_PIPELINE_CACHE_BYTES set "LEONIDA_PIPELINE_CACHE_BYTES=4294967296"
if not defined LEONIDA_KBM_GTA set "LEONIDA_KBM_GTA=1"
if not defined LEONIDA_KEYBOARD_PAD set "LEONIDA_KEYBOARD_PAD=always"
"%DIR%gta6rt.exe" "%GAME_EXE%"
EOF
         ;;
      *)
         error "Unknown portable target: $target (use linux-nvidia, linux-amd, windows, all)"
         exit 1
         ;;
   esac

   python3 - "$stage" "$archive" <<'PY'
import os, sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zf:
    for root, _, files in os.walk(src):
        for name in sorted(files):
            full = os.path.join(root, name)
            arc = os.path.relpath(full, src)
            zf.write(full, arc)
PY
   success "Created portable package: $archive"
}

package_portable() {
   local choice="${1:-}"
   if [ -z "$choice" ]; then
      printc "Select portable target:"
      printc "1) linux-nvidia"
      printc "2) linux-amd"
      printc "3) windows"
      printc "4) all"
      read -r -p "Choice [1-4]: " choice
   fi
   case "$choice" in
      1|linux-nvidia) choice="linux-nvidia" ;;
      2|linux-amd) choice="linux-amd" ;;
      3|windows|windows-nvidia) choice="windows" ;;
      4|all) choice="all" ;;
      *)
         error "Invalid portable choice: $choice"
         exit 1
         ;;
   esac

   if [ ! -f "$ROOT_DIR/runtime/build-windows/gta6rt.exe" ] || [ ! -f "$ROOT_DIR/runtime/build-windows/gta6rt_tls_host.dll" ]; then
      info "Compiled Windows runtime not found in runtime/build-windows; building first..."
      compile_rt
   fi

   mkdir -p "$ROOT_DIR/out"
   if [ "$choice" = "all" ]; then
      package_one_portable linux-nvidia
      package_one_portable linux-amd
      package_one_portable windows
   else
      package_one_portable "$choice"
   fi
}

update() {
   info "Updating the project"
   git remote set-url origin "$ORIGIN" 2>/dev/null || true
   git pull origin
   git submodule update --init --recursive
   success "Project Updated"
}

get_args() {
   local action=""
   local target_arg=""
   while [ "$#" -gt 0 ]; do
      case "$1" in
         -a|--amd)
            GPU_TARGET="amd"
            ;;
         -n|--nvidia)
            GPU_TARGET="nvidia"
            ;;
         h|help|-h|--help)
            help_menu
            ;;
         i|install|-i|--install|c|compile|-c|--compile)
            action="install"
            ;;
         b|boot|-b|--boot)
            action="boot"
            ;;
         u|update|-u|--update)
            action="update"
            ;;
         p|portable|-p|--portable)
            action="portable"
            ;;
         *)
            if [ -z "$target_arg" ]; then
               target_arg="$1"
            else
               help_menu
            fi
            ;;
      esac
      shift
   done

   case "$action" in
      install)
         compile_rt "$target_arg"
         ;;
      boot)
         boot "$target_arg"
         ;;
      portable)
         package_portable "$target_arg"
         ;;
      update)
         update
         ;;
      "")
         info "No operation specified, doing all"
         update
         if if_installed; then
            info "Skipping installation"
         else
            info "Installing"
            compile_rt
         fi
         boot "$target_arg"
         ;;
   esac
}

#### Execution ####
banner
get_args "$@"

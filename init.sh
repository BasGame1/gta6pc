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
AMD_ARGS=""

# Default is nvidia, for amd add the neccesary args
ARGS="$NVD_ARGS"



help_menu() {
   printc "---HELP MENU---"
   printc "USAGE: ./init.sh [-i|-c|-u|-b|-h] [exe_path]"
   printc "-i, -c Compiles the runtime and files (install)"
   printc "-b     Boots the game (uses 2nd arg if provided, otherwise hardcoded EXE_PATH)"
   printc "-u     Updates the project to the latest version"
   printc "-h     Shows this menu"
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
   printc "Compiling the runtime and files"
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

update() {
   info "Updating the project"
   git remote set-url origin "$ORIGIN" 2>/dev/null || true
   git pull origin
   git submodule update --init --recursive
   success "Project Updated"
}

get_args() {
   if [ -n "${1:-}" ]; then
      case "$1" in
         h|help|-h|--help)
            help_menu
            ;;
         i|install|-i|--install|c|compile|-c|--compile)
            compile_rt "${2:-}"
            ;;
         b|boot|-b|--boot)
            boot "${2:-}"
            ;;
         u|update|-u|--update)
            update
            ;;
         *)
            help_menu
            ;;
      esac
   else
      info "No operation specified, doing all"
      update
      if if_installed; then
         info "Skipping installation"
      else
         info "Installing"
         compile_rt
      fi
      boot
   fi
}

#### Execution ####
banner
get_args "${1:-}" "${2:-}"

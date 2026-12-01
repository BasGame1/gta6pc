#!/bin/bash

. scripts/helper.sh || { echo "Could not load helper, exiting" && exit 255; }

ROOT_DIR="$(pwd)"

# !! Hardcode the path to your game executable here if you don't want to pass it as the 2nd argument
EXE_PATH=''
ORIGIN="https://github.com/BasGame1/gta6pc.git"
NVD_ARGS="DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/10_nvidia.json __VK_LAYER_NV_optimus=NVIDIA_only DXVK_FILTER_DEVICE_NAME=NVIDIA LEONIDA_RUNTIME=\"$ROOT_DIR/d3d12/target/x86_64-pc-windows-gnu/release/leonida.exe\" LEONIDA_VKD3D=\"$ROOT_DIR/dist/linux/vkd3d-proton\""
AMD_ARGS=""

# Default is nvidia, for amd add the neccesary args
ARGS="$NVD_ARGS"



help_menu() {
   printc "---HELP MENU---"
   printc "USAGE: ./init.sh [-i|-u|-b|-h] [exe_path]"
   printc "-i Installs and compiles files"
   printc "-b Boots the game (uses 2nd arg if provided, otherwise hardcoded EXE_PATH)"
   printc "-u Updates the project to the latest version"
   printc "-h Shows this menu"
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

install() {
   # Comment until the final build is finished
   info "Installing and compiling files"
   git submodule update --init --recursive
   #git apply patches/wine-fixes.patch
   rustup target add x86_64-pc-windows-gnu
   #make
   #cargo build --manifest-path d3d12/Cargo.toml --release --target x86_64-pc-windows-gnu --locked --bin leonida
   mkdir -p "$ROOT_DIR/dist/linux/vkd3d-proton"
   #python3 -I scripts/fetch_vkd3d_proton.py --out "$ROOT_DIR/dist/linux/vkd3d-proton"
   #"$ROOT_DIR/scripts/Build.sh"
   mark_installed
   success "Install completed"
}

boot() {
   if [ -n "$1" ]; then
      EXE_PATH="$1"
   else
      info "No exe path provided, using hardcoded one"
   fi
   if [ -z "$EXE_PATH" ] || [ ! -f "$EXE_PATH" ]; then
      error "The path to the executable is not valid, check again"
      exit 1
   fi
   info "Booting GTA VI using: $EXE_PATH"
   eval "$ARGS \"$ROOT_DIR/scripts/play-linux.sh\" \"$EXE_PATH\"" &
}

update() {
   info "Updating the project"
   git remote set-url origin "$ORIGIN" 2>/dev/null || true
   git pull origin
   git submodule update --init --recursive
   success "Project Updated"
}

get_args() {
   if [ -n "$1" ]; then
      case "$1" in
         h|help|-h|--help)
            help_menu
            ;;
         i|install|-i|--install)
            install
            ;;
         b|boot|-b|--boot)
            boot $2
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
         install
      fi
      boot
   fi
}

#### Execution ####
banner
get_args "$1" "$2"

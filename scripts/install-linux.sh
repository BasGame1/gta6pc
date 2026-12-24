#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(pwd)/gta6build"
GIT_REPO="github.com"
REPO="BasGame1/gta6pc"
EXE_PATH=""
MANAGER=""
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

GRAD_R=(255 242 145 20)
GRAD_G=(195 92  85  120)
GRAD_B=(113 162 245 255)

_print_gradient() {
   local text="$1"
   local len="${#text}"
   local ref_len="${2:-$len}"

   if (( len == 0 )); then
      return
   fi

   local denom=$(( ref_len > 1 ? ref_len - 1 : 1 ))
   local i char pos seg t r g b

   for (( i = 0; i < len; i++ )); do
      char="${text:i:1}"
      if [[ "$char" == " " ]]; then
         printf ' '
         continue
      fi

      pos=$(( i * 3000 / denom ))
      seg=$(( pos / 1000 ))
      t=$(( pos % 1000 ))

      if (( seg >= 3 )); then
         seg=2
         t=1000
      fi

      r=$(( GRAD_R[seg] + (GRAD_R[seg+1] - GRAD_R[seg]) * t / 1000 ))
      g=$(( GRAD_G[seg] + (GRAD_G[seg+1] - GRAD_G[seg]) * t / 1000 ))
      b=$(( GRAD_B[seg] + (GRAD_B[seg+1] - GRAD_B[seg]) * t / 1000 ))

      printf '\e[1;38;2;%d;%d;%dm%s' "$r" "$g" "$b" "$char"
   done
   printf '\e[0m'
}

banner() {
   local lines
   mapfile -t lines << 'EOF'
  _____   _______      ___      _____    _____     _____ 
 / ____| |__   __|    /   \    |___  \  |  __ \   / ____|
| |  __     | |      /  ^  \      / /   | |__) | | |     
| | |_ |    | |     /  /_\  \    / /    |  ___/  | |     
| |__| |    | |    /  _____  \  / /___  | |      | |____ 
 \_____|    |_|   /_/       \_\|______| |_|       \_____|
                  |_|       |_|                          
EOF

   local max_len=0
   local line
   for line in "${lines[@]}"; do
      if (( ${#line} > max_len )); then
         max_len=${#line}
      fi
   done

   for line in "${lines[@]}"; do
      _print_gradient "$line" "$max_len"
      printf '\n'
   done
}

error() {
   printf '\e[1;38;2;255;65;65mERROR:\e[0m %s\n' "$*" >&2
}

info() {
   _print_gradient "INFO:"
   printf ' %s\n' "$*"
}

success() {
   printf '\e[1;38;2;50;220;100mSUCCESSFUL:\e[0m %s\n' "$*"
}

printc() {
   _print_gradient "$*"
   printf '\n'
}

is_cloned() {
   if [ ! -f "$ROOT_DIR/init.sh" ] || [ ! -d "$ROOT_DIR/.git" ]; then
      info "Repo not cloned"
      return 1
   else
      info "Repo cloned"
      return 0
   fi
}

check_rootd() {
   local idx=1
   local base_dir="$ROOT_DIR"
   while [ -d "$ROOT_DIR" ]; do
      ROOT_DIR="${base_dir}_${idx}"
      idx=$(( idx + 1 ))
   done
}

clone_repo() {
   git clone "https://$GIT_REPO/$REPO.git" "$ROOT_DIR"
   git -C "$ROOT_DIR" submodule update --init --recursive
}

get_manager() {
   local pkg_mgr
   for pkg_mgr in apt-get pacman dnf zypper apk; do
      if command -v "$pkg_mgr" >/dev/null 2>&1; then
         MANAGER="$pkg_mgr"
         return 0
      fi
   done
   return 1
}

install_debian_ubuntu() {
   printc "Distro family: Debian/Ubuntu"
   sudo apt-get update
   sudo apt-get install -y \
      git curl ca-certificates \
      python3 python3-venv python3-numpy python3-pil \
      cmake ninja-build clang lld llvm \
      mingw-w64 wine64 winetricks \
      vulkan-tools libvulkan-dev \
      dotnet-sdk-8.0
}

install_arch() {
   printc "Distro family: Arch"
   sudo pacman -S --needed --noconfirm \
      git curl ca-certificates \
      python python-numpy python-pillow \
      cmake ninja clang lld llvm \
      mingw-w64-gcc wine winetricks \
      vulkan-tools vulkan-headers vulkan-icd-loader \
      dotnet-sdk
}

install_fedora() {
   printc "Distro family: Fedora"
   sudo dnf install -y \
      git curl ca-certificates \
      python3 python3-numpy python3-pillow \
      cmake ninja-build clang lld llvm \
      mingw64-gcc mingw64-gcc-c++ wine winetricks \
      vulkan-tools vulkan-loader-devel vulkan-headers \
      dotnet-sdk-8.0
}

install_opensuse() {
   printc "Distro family: openSUSE"
   sudo zypper --non-interactive refresh
   sudo zypper --non-interactive install -y \
      git curl ca-certificates \
      python3 python3-numpy python3-Pillow \
      cmake ninja clang lld llvm \
      mingw64-cross-gcc mingw64-cross-gcc-c++ wine winetricks \
      vulkan-tools vulkan-devel vulkan-headers \
      dotnet-sdk-8_0
}

install_alpine() {
   printc "Distro family: Alpine"
   sudo apk update
   sudo apk add --no-cache \
      git curl ca-certificates bash \
      python3 py3-numpy py3-pillow \
      cmake ninja clang lld llvm \
      mingw-w64-gcc wine \
      vulkan-tools vulkan-headers vulkan-loader \
      dotnet8-sdk
}

install_distro_deps() {
   if [ ! -f /etc/os-release ]; then
      error "/etc/os-release not found; cannot detect Linux distribution."
      exit 1
   fi

   # shellcheck disable=SC1091
   . /etc/os-release
   local id_like_val="${ID_LIKE:-}"

   case "$ID" in
      ubuntu|debian|linuxmint|pop)
         install_debian_ubuntu
         ;;
      arch|cachyos|endeavouros|manjaro)
         install_arch
         ;;
      fedora|rhel|centos|rocky|almalinux)
         install_fedora
         ;;
      opensuse*|sles)
         install_opensuse
         ;;
      alpine)
         install_alpine
         ;;
      *)
         if [[ "$id_like_val" == *"debian"* ]] || [[ "$id_like_val" == *"ubuntu"* ]]; then
            install_debian_ubuntu
         elif [[ "$id_like_val" == *"arch"* ]]; then
            install_arch
         elif [[ "$id_like_val" == *"fedora"* ]] || [[ "$id_like_val" == *"rhel"* ]]; then
            install_fedora
         elif [[ "$id_like_val" == *"suse"* ]]; then
            install_opensuse
         else
            error "Unsupported distro: ID=$ID ID_LIKE=$id_like_val"
            exit 1
         fi
         ;;
   esac
}

check_deps() {
   local missing=()
   local cmd
   local req=(git curl python3 cmake ninja clang lld dotnet)
   if [ "$GPU_TARGET" = "amd" ]; then
      req+=(glslangValidator)
   fi
   for cmd in "${req[@]}"; do
      if ! command -v "$cmd" >/dev/null 2>&1; then
         missing+=("$cmd")
      fi
   done
   if ! command -v wine >/dev/null 2>&1 && ! command -v wine64 >/dev/null 2>&1; then
      missing+=("wine")
   fi
   if (( ${#missing[@]} > 0 )); then
      error "Missing required tools after package installation: ${missing[*]}"
      exit 255
   fi

   local py_ver py_major py_minor
   py_ver="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}")')"
   py_major="$(echo "$py_ver" | cut -d '.' -f 1)"
   py_minor="$(echo "$py_ver" | cut -d '.' -f 2)"

   if (( py_major < 3 )) || { (( py_major == 3 )) && (( py_minor < 12 )); }; then
      error "Python version is $py_ver; expected 3.12 or newer."
      exit 255
   fi
   success "All required dependencies found (Python $py_ver)."
}

installation() {
   while [ "$#" -gt 0 ]; do
      case "$1" in
         -a|--amd)
            GPU_TARGET="amd"
            ;;
         -n|--nvidia)
            GPU_TARGET="nvidia"
            ;;
         -h|--help)
            printc "USAGE: ./install-linux.sh [-a|--amd|-n|--nvidia]"
            exit 0
            ;;
         *)
            error "Unknown option: $1"
            exit 2
            ;;
      esac
      shift
   done

   banner
   detect_gpu
   get_manager || true
   install_distro_deps
   check_deps

   if command -v rustup >/dev/null 2>&1; then
      info "Adding rust target x86_64-pc-windows-gnu"
      rustup target add x86_64-pc-windows-gnu
   else
      info "rustup not found; installing rustup via official script..."
      curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --target x86_64-pc-windows-gnu
      # shellcheck disable=SC1091
      [ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
   fi

   if is_cloned; then
      printc "Repo is already cloned at $ROOT_DIR"
   else
      printc "Cloning repo"
      check_rootd
      clone_repo
   fi

   if ! command -v xwin >/dev/null 2>&1; then
      printc "Installing xwin"
      cargo install xwin --locked
   fi

   if command -v xwin >/dev/null 2>&1; then
      xwin --accept-license splat --output "$HOME/.local/share/xwin-sdk"
   fi

   local gpu_flag="-n"
   if [ "$GPU_TARGET" = "amd" ]; then
      gpu_flag="-a"
   fi
   if [ -f "$ROOT_DIR/init.sh" ]; then
      chmod +x "$ROOT_DIR/init.sh"
      (cd "$ROOT_DIR" && ./init.sh "$gpu_flag" -i)
   fi

   export WINEPREFIX="$HOME/.local/share/leonida-wine"
   mkdir -p "$WINEPREFIX"
   if command -v wineboot >/dev/null 2>&1; then
      wineboot -u
   fi

   success "Project successfully cloned and prepared"

   local user_sel=""
   if [ -t 0 ]; then
      read -r -p "Do you want to boot it now? [y/N] " -n 1 user_sel || true
      printf '\n'
   elif [ -r /dev/tty ]; then
      read -r -p "Do you want to boot it now? [y/N] " -n 1 user_sel </dev/tty || true
      printf '\n'
   else
      info "Non-interactive shell; skipping boot prompt."
      exit 0
   fi

   case "$user_sel" in
      y|Y)
         if [ -z "$EXE_PATH" ]; then
            if [ -t 0 ]; then
               read -r -p "Introduce the path to the executable (or leave empty to search): " EXE_PATH || true
            elif [ -r /dev/tty ]; then
               read -r -p "Introduce the path to the executable (or leave empty to search): " EXE_PATH </dev/tty || true
            fi
         fi
         if [ -z "$EXE_PATH" ]; then
            info "Searching for game_scarlett_master.exe..."
            EXE_PATH="$(find /home /mnt /media /run/media -name "game_scarlett_master.exe" 2>/dev/null | head -n 1 || true)"
            if [ -n "$EXE_PATH" ]; then
               success "Match found at $EXE_PATH"
            fi
         fi
         if [ -z "$EXE_PATH" ] || [ ! -f "$EXE_PATH" ]; then
            error "The path '$EXE_PATH' does not exist"
            exit 1
         fi
         info "Booting the game!"
         if [ -x "$ROOT_DIR/init.sh" ]; then
            (cd "$ROOT_DIR" && ./init.sh -b "$EXE_PATH")
         fi
         ;;
      n|N|"")
         info "Skipping boot"
         exit 0
         ;;
      *)
         error "Unknown option"
         exit 255
         ;;
   esac
}

installation "$@"

@echo off
setlocal EnableExtensions DisableDelayedExpansion

set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"

set "HELPER=%ROOT_DIR%\scripts\helper.bat"
if not exist "%HELPER%" (
   echo Could not load helper, exiting
   exit /b 255
)

rem !! Hardcode the path to your game executable here if you don't want to pass it as the 2nd argument
set "GAME_EXE="
set "GAME_DIR=C:\path\to\GTA6.Xbox.v1.0.2.1"
set "WORK_DIR=%USERPROFILE%\Downloads\work"
set "OUT_DIR=%USERPROFILE%\Downloads\work\out"
set "ORIGIN=https://github.com/BasGame1/gta6pc.git"
set "INSTALL_MARKER=%ROOT_DIR%\logs\installed"

set "LEONIDA_D3D12=vulkan"
set "LEONIDA_VK_DEVICE=NVIDIA"
set "LEONIDA_ARENA_MB=2048"
set "LEONIDA_PIPELINE_CACHE_BYTES=4294967296"
set "LEONIDA_KBM_GTA=1"
set "LEONIDA_KEYBOARD_PAD=always"
rem set "LEONIDA_TITLE_WATCHDOG=0"
rem set "LEONIDA_TITLE_WATCHDOG_KICK=<trap_rva>,<kick_rva>"

call "%HELPER%" banner

set "GPU_TARGET="
set "ACTION="
set "ARG2="

:parse_args
if "%~1"=="" goto :args_done
if /I "%~1"=="-a" (
   set "GPU_TARGET=amd"
   shift
   goto :parse_args
)
if /I "%~1"=="--amd" (
   set "GPU_TARGET=amd"
   shift
   goto :parse_args
)
if /I "%~1"=="-n" (
   set "GPU_TARGET=nvidia"
   shift
   goto :parse_args
)
if /I "%~1"=="--nvidia" (
   set "GPU_TARGET=nvidia"
   shift
   goto :parse_args
)
if "%ACTION%"=="" (
   set "ACTION=%~1"
) else if "%ARG2%"=="" (
   set "ARG2=%~1"
)
shift
goto :parse_args

:args_done
if "%GPU_TARGET%"=="" call :detect_gpu
if /I "%GPU_TARGET%"=="amd" (
   set "LEONIDA_VK_DEVICE=AMD"
   call "%HELPER%" info "GPU target: amd (experimental third_party/PengVIn build is Linux-only; using Windows gta6rt with LEONIDA_VK_DEVICE=AMD)"
) else (
   set "LEONIDA_VK_DEVICE=NVIDIA"
   call "%HELPER%" info "GPU target: nvidia"
)

set "ARG1=%ACTION%"

if "%ARG1%"=="" goto :default_flow
if /I "%ARG1%"=="-h" goto :help_menu
if /I "%ARG1%"=="--help" goto :help_menu
if /I "%ARG1%"=="h" goto :help_menu
if /I "%ARG1%"=="help" goto :help_menu

if /I "%ARG1%"=="-c" goto :compile_cmd
if /I "%ARG1%"=="--compile" goto :compile_cmd
if /I "%ARG1%"=="c" goto :compile_cmd
if /I "%ARG1%"=="compile" goto :compile_cmd
if /I "%ARG1%"=="-i" goto :compile_cmd
if /I "%ARG1%"=="--install" goto :compile_cmd
if /I "%ARG1%"=="i" goto :compile_cmd
if /I "%ARG1%"=="install" goto :compile_cmd

if /I "%ARG1%"=="-b" goto :boot_cmd
if /I "%ARG1%"=="--boot" goto :boot_cmd
if /I "%ARG1%"=="b" goto :boot_cmd
if /I "%ARG1%"=="boot" goto :boot_cmd

if /I "%ARG1%"=="-u" goto :update_cmd
if /I "%ARG1%"=="--update" goto :update_cmd
if /I "%ARG1%"=="u" goto :update_cmd
if /I "%ARG1%"=="update" goto :update_cmd

if /I "%ARG1%"=="-p" goto :portable_cmd
if /I "%ARG1%"=="--portable" goto :portable_cmd
if /I "%ARG1%"=="p" goto :portable_cmd
if /I "%ARG1%"=="portable" goto :portable_cmd

goto :help_menu

:help_menu
call "%HELPER%" printc "---HELP MENU---"
call "%HELPER%" printc "USAGE: init.bat [-a|-n] [-c|-i|-u|-b|-p|-h] [exe_path|portable_target]"
call "%HELPER%" printc "-a, --amd      Force AMD target (experimental third_party/PengVIn build is Linux-only)"
call "%HELPER%" printc "-n, --nvidia   Force NVIDIA target (skip GPU auto-detection)"
call "%HELPER%" printc "-c, -i         Compiles the runtime and files (install)"
call "%HELPER%" printc "-b, --boot     Boots the game (uses 2nd arg if provided, otherwise hardcoded GAME_EXE)"
call "%HELPER%" printc "-p, --portable Packs portable zip(s) in out\ (linux-nvidia, linux-amd, windows, all)"
call "%HELPER%" printc "-u, --update   Updates the project to the latest version"
call "%HELPER%" printc "-h, --help     Shows this menu"
call "%HELPER%" printc "In case no arg is provided, it will update, try to install and boot"
exit /b 0

:detect_gpu
set "GPU_INFO="
for /f "usebackq delims=" %%G in (`powershell -NoProfile -Command "Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name" 2^>nul`) do (
   echo %%G | findstr /I "NVIDIA GeForce" >nul && set "GPU_TARGET=nvidia"
   if "%GPU_TARGET%"=="" echo %%G | findstr /I "AMD Radeon" >nul && set "GPU_TARGET=amd"
)
if "%GPU_TARGET%"=="" (
   call "%HELPER%" info "Could not detect GPU vendor; defaulting to nvidia (use -a for AMD, -n for NVIDIA)."
   set "GPU_TARGET=nvidia"
)
exit /b 0

:default_flow
call "%HELPER%" info "No operation specified, doing all"
call :do_update
if errorlevel 1 exit /b 1

if exist "%INSTALL_MARKER%" (
   call "%HELPER%" info "Skipping installation"
) else (
   call "%HELPER%" info "Installing"
   call :do_compile
   if errorlevel 1 exit /b 1
)

call :do_boot
exit /b %ERRORLEVEL%

:update_cmd
call :do_update
exit /b %ERRORLEVEL%

:compile_cmd
call :do_compile
exit /b %ERRORLEVEL%

:boot_cmd
call :do_boot
exit /b %ERRORLEVEL%

:do_update
call "%HELPER%" info "Updating the project"
git remote set-url origin "%ORIGIN%" >nul 2>nul
git pull origin
if errorlevel 1 (
   call "%HELPER%" error "git pull origin failed"
   exit /b 1
)
git submodule update --init --recursive
if errorlevel 1 (
   call "%HELPER%" error "git submodule update failed"
   exit /b 1
)
call "%HELPER%" success "Project Updated"
exit /b 0

:do_compile
call "%HELPER%" printc "Compiling the runtime and files"
for %%T in (git python cmake ninja dotnet) do (
   where %%T >nul 2>nul
   if errorlevel 1 (
      call "%HELPER%" error "Missing required tool: %%T"
      exit /b 1
   )
)
git submodule update --init --recursive
if errorlevel 1 (
   call "%HELPER%" error "git submodule update failed"
   exit /b 1
)

if exist "%ROOT_DIR%\tools\rpf9dump\rpf9dump.csproj" (
   dotnet build "%ROOT_DIR%\tools\rpf9dump\rpf9dump.csproj" -c Release
   if errorlevel 1 (
      call "%HELPER%" error "dotnet build for rpf9dump failed"
      exit /b 1
   )
)

if exist "%ROOT_DIR%\runtime\CMakeLists.txt" (
   cmake -S "%ROOT_DIR%\runtime" -B "%ROOT_DIR%\runtime\build\windows" -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo
   if errorlevel 1 (
      call "%HELPER%" error "cmake configure failed"
      exit /b 1
   )
   cmake --build "%ROOT_DIR%\runtime\build\windows" --target gta6rt gta6rt_tls_host
   if errorlevel 1 (
      call "%HELPER%" error "cmake build for gta6rt failed"
      exit /b 1
   )
)

if exist "%ROOT_DIR%\make_game.py" (
   if not "%ARG2%"=="" set "GAME_DIR=%ARG2%"
   if exist "%GAME_DIR%" (
      if not exist "%WORK_DIR%" mkdir "%WORK_DIR%"
      if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
      python -I "%ROOT_DIR%\make_game.py" --game "%GAME_DIR%" --work "%WORK_DIR%" --out "%OUT_DIR%" --runtime-build "%ROOT_DIR%\runtime\build\windows" --with-extension
      if exist "%ROOT_DIR%\tools\build_victory_extension.py" (
         python -I "%ROOT_DIR%\tools\build_victory_extension.py" --out "%OUT_DIR%"
      )
   ) else (
      call "%HELPER%" info "Game directory not found (%GAME_DIR%); skipping make_game.py."
   )
)

if not exist "%ROOT_DIR%\logs" mkdir "%ROOT_DIR%\logs"
type nul > "%INSTALL_MARKER%"
call "%HELPER%" success "Install completed"
exit /b 0

:do_boot
if not "%ARG2%"=="" (
   set "GAME_EXE=%ARG2%"
) else (
   call "%HELPER%" info "No exe path provided, using hardcoded one"
)

if "%GAME_EXE%"=="" (
   call "%HELPER%" error "The path to the executable is not valid, check again"
   exit /b 1
)

if not exist "%GAME_EXE%\" (
   if not exist "%GAME_EXE%" (
      call "%HELPER%" error "The path to the executable is not valid, check again"
      exit /b 1
   )
)

call "%HELPER%" info "Booting GTA VI using: %GAME_EXE%"

if exist "%OUT_DIR%\gta6rt.exe" (
   "%OUT_DIR%\gta6rt.exe" "%GAME_EXE%"
   exit /b %ERRORLEVEL%
)

if exist "%ROOT_DIR%\scripts\play-d3d12.ps1" (
   powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT_DIR%\scripts\play-d3d12.ps1" -GameDir "%GAME_EXE%"
   exit /b %ERRORLEVEL%
)

if exist "%ROOT_DIR%\Launcher.bat" (
   call "%ROOT_DIR%\Launcher.bat" "%GAME_EXE%"
   exit /b %ERRORLEVEL%
)

if exist "%ROOT_DIR%\tools\leonida_launcher.py" (
   python -I "%ROOT_DIR%\tools\leonida_launcher.py" "%GAME_EXE%"
   exit /b %ERRORLEVEL%
)

call "%HELPER%" error "No launcher script found"
exit /b 1

:portable_cmd
set "P_CHOICE=%ARG2%"
if "%P_CHOICE%"=="" (
   call "%HELPER%" printc "Select portable target:"
   call "%HELPER%" printc "1) linux-nvidia"
   call "%HELPER%" printc "2) linux-amd"
   call "%HELPER%" printc "3) windows"
   call "%HELPER%" printc "4) all"
   set /p "P_CHOICE=Choice [1-4]: "
)
if "%P_CHOICE%"=="1" set "P_CHOICE=linux-nvidia"
if "%P_CHOICE%"=="2" set "P_CHOICE=linux-amd"
if "%P_CHOICE%"=="3" set "P_CHOICE=windows"
if /I "%P_CHOICE%"=="windows-nvidia" set "P_CHOICE=windows"
if "%P_CHOICE%"=="4" set "P_CHOICE=all"

if not exist "%ROOT_DIR%\runtime\build-windows\gta6rt.exe" (
   call "%HELPER%" error "Compiled runtime not found in runtime\build-windows\. Run init.bat -i first."
   exit /b 1
)
if not exist "%ROOT_DIR%\out" mkdir "%ROOT_DIR%\out"

if /I "%P_CHOICE%"=="all" (
   call :pack_one linux-nvidia || exit /b 1
   call :pack_one linux-amd || exit /b 1
   call :pack_one windows || exit /b 1
   exit /b 0
)
if /I "%P_CHOICE%"=="linux-nvidia" goto :pack_single
if /I "%P_CHOICE%"=="linux-amd" goto :pack_single
if /I "%P_CHOICE%"=="windows" goto :pack_single
call "%HELPER%" error "Invalid portable choice: %P_CHOICE%"
exit /b 1

:pack_single
call :pack_one "%P_CHOICE%"
exit /b %ERRORLEVEL%

:pack_one
set "TARGET=%~1"
set "STAGE=%ROOT_DIR%\out\portable\%TARGET%"
set "ARCHIVE=%ROOT_DIR%\out\portable-%TARGET%.zip"
if exist "%STAGE%" rmdir /s /q "%STAGE%"
if exist "%ARCHIVE%" del /q "%ARCHIVE%"
mkdir "%STAGE%"
copy /y "%ROOT_DIR%\runtime\build-windows\gta6rt.exe" "%STAGE%\" >nul
copy /y "%ROOT_DIR%\runtime\build-windows\gta6rt_tls_host.dll" "%STAGE%\" >nul

if /I "%TARGET%"=="windows" (
   > "%STAGE%\run.bat" (
      echo @echo off
      echo setlocal
      echo set "DIR=%%~dp0"
      echo set "GAME_EXE=%%~1"
      echo if "%%GAME_EXE%%"=="" for %%%%F in ^("%%DIR%%*.exe"^) do if /I not "%%%%~nxF"=="gta6rt.exe" if "%%GAME_EXE%%"=="" set "GAME_EXE=%%%%~fF"
      echo if "%%GAME_EXE%%"=="" ^(echo Usage: run.bat [path\to\game.exe] ^& exit /b 1^)
      echo set "LEONIDA_D3D12=vulkan"
      echo if not defined LEONIDA_VK_DEVICE set "LEONIDA_VK_DEVICE=NVIDIA"
      echo "%%DIR%%gta6rt.exe" "%%GAME_EXE%%"
   )
) else (
   set "VK_DEV=NVIDIA"
   if /I "%TARGET%"=="linux-amd" (
      set "VK_DEV=AMD"
      if exist "%ROOT_DIR%\runtime\amd\generated" (
         mkdir "%STAGE%\amd"
         xcopy /e /i /y "%ROOT_DIR%\runtime\amd\generated" "%STAGE%\amd\generated" >nul
         if exist "%ROOT_DIR%\runtime\build-windows\amd\leonida_amd_compat.lib" copy /y "%ROOT_DIR%\runtime\build-windows\amd\leonida_amd_compat.lib" "%STAGE%\amd\" >nul
      )
   )
   > "%STAGE%\run.sh" (
      echo #!/bin/bash
      echo set -euo pipefail
      echo DIR="$(cd "$(dirname "$0")" && pwd)"
      echo GAME_EXE="${1:-}"
      echo if [ -z "$GAME_EXE" ]; then for f in "$DIR"/*.exe; do [ -e "$f" ] ^|^| continue; [ "$(basename "$f")" = "gta6rt.exe" ] ^&^& continue; GAME_EXE="$f"; break; done; fi
      echo [ -n "$GAME_EXE" ] ^&^& [ -f "$GAME_EXE" ] ^|^| { echo "Usage: ./run.sh [path/to/game.exe]" ^>^&2; exit 1; }
      echo export WINEPREFIX="${WINEPREFIX:-$DIR/wineprefix}" LEONIDA_D3D12=vulkan LEONIDA_VK_DEVICE=%VK_DEV%
      echo exec wine "$DIR/gta6rt.exe" "$GAME_EXE"
   )
)
powershell -NoProfile -Command "Compress-Archive -Path '%STAGE%\*' -DestinationPath '%ARCHIVE%' -Force"
if errorlevel 1 (
   call "%HELPER%" error "Failed to create %ARCHIVE%"
   exit /b 1
)
call "%HELPER%" success "Created portable package: %ARCHIVE%"
exit /b 0

@echo off
setlocal EnableExtensions DisableDelayedExpansion

set "BASE_DIR=%CD%\gta6build"
set "ROOT_DIR=%BASE_DIR%"
set "GIT_REPO=github.com"
set "REPO=BasGame1/gta6pc"
set "EXE_PATH="
set "GPU_TARGET="
set "HELPER=%~dp0helpers\helper.bat"
if not exist "%HELPER%" if exist "%~dp0scripts\helper.bat" set "HELPER=%~dp0scripts\helper.bat"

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
if /I "%~1"=="-h" (
   call :log printc "USAGE: install-windows.bat [-a|--amd|-n|--nvidia]"
   exit /b 0
)
shift
goto :parse_args

:args_done
if exist "%HELPER%" (
   call "%HELPER%" banner
)

if "%GPU_TARGET%"=="" (
   for /f "usebackq delims=" %%G in (`powershell -NoProfile -Command "Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name" 2^>nul`) do (
      echo %%G | findstr /I "NVIDIA GeForce" >nul && set "GPU_TARGET=nvidia"
      if "%GPU_TARGET%"=="" echo %%G | findstr /I "AMD Radeon" >nul && set "GPU_TARGET=amd"
   )
)
if "%GPU_TARGET%"=="" (
   call :log info "Could not detect GPU vendor; defaulting to nvidia (use -a for AMD, -n for NVIDIA)."
   set "GPU_TARGET=nvidia"
)
if /I "%GPU_TARGET%"=="amd" (
   call :log info "GPU target: amd (experimental third_party/PengVIn build is Linux-only; using Windows gta6rt with LEONIDA_VK_DEVICE=AMD)"
   set "GPU_FLAG=-a"
) else (
   call :log info "GPU target: nvidia"
   set "GPU_FLAG=-n"
)

where winget >nul 2>nul
if errorlevel 1 (
   call :log error "winget was not found. Install App Installer first."
   exit /b 1
)

call :log info "Installing dependencies via winget..."
winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
winget install --id Python.Python.3.12 -e --accept-source-agreements --accept-package-agreements
winget install --id Kitware.CMake -e --accept-source-agreements --accept-package-agreements
winget install --id Ninja-build.Ninja -e --accept-source-agreements --accept-package-agreements
winget install --id LLVM.LLVM -e --accept-source-agreements --accept-package-agreements
winget install --id Microsoft.DotNet.SDK.8 -e --accept-source-agreements --accept-package-agreements
winget install --id Rustlang.Rustup -e --accept-source-agreements --accept-package-agreements

set "PATH=%ProgramFiles%\Git\cmd;%ProgramFiles%\CMake\bin;%ProgramFiles%\LLVM\bin;%USERPROFILE%\.cargo\bin;%PATH%"

for %%T in (git python cmake ninja clang dotnet rustup) do (
   where %%T >nul 2>nul
   if errorlevel 1 (
      call :log error "Missing required tool in PATH: %%T"
      exit /b 255
   )
)
call :log success "All required dependencies found."

call :log info "Installing Python packages pip, numpy, and pillow..."
python -m pip install --upgrade pip numpy pillow
if errorlevel 1 (
   call :log error "Failed to install Python packages."
   exit /b 1
)

where rustup >nul 2>nul
if not errorlevel 1 (
   call :log info "Adding rust target x86_64-pc-windows-msvc..."
   rustup target add x86_64-pc-windows-msvc
)

set /a "idx=1"
:check_dir
if exist "%ROOT_DIR%" (
   if exist "%ROOT_DIR%\init.bat" if exist "%ROOT_DIR%\.git" goto :repo_ready
   set "ROOT_DIR=%BASE_DIR%_%idx%"
   set /a "idx+=1"
   goto :check_dir
)

:repo_ready

if exist "%ROOT_DIR%\init.bat" if exist "%ROOT_DIR%\.git" (
   call :log info "Repo already exists at \"%ROOT_DIR%\""
) else (
   call :log info "Cloning https://%GIT_REPO%/%REPO%.git into \"%ROOT_DIR%\"..."
   git clone "https://%GIT_REPO%/%REPO%.git" "%ROOT_DIR%"
   if errorlevel 1 (
      call :log error "git clone failed."
      exit /b 1
   )
   call :log info "Initializing Git submodules..."
   git -C "%ROOT_DIR%" submodule update --init --recursive
   if errorlevel 1 (
      call :log error "git submodule update failed."
      exit /b 1
   )
)

if exist "%ROOT_DIR%\d3d12\Get-D3D12.cmd" (
   call :log info "Fetching D3D12 SDK..."
   pushd "%ROOT_DIR%\d3d12"
   call Get-D3D12.cmd
   if errorlevel 1 (
      popd
      call :log error "Get-D3D12.cmd failed."
      exit /b 1
   )
   popd
)

if exist "%ROOT_DIR%\init.bat" (
   call :log info "Running initial build via init.bat %GPU_FLAG% -i..."
   call "%ROOT_DIR%\init.bat" %GPU_FLAG% -i
   if errorlevel 1 (
      call :log error "Initial build failed."
      exit /b 1
   )
)

call :log success "Windows setup completed."

set "BOOT_NOW="
call :log printc "Do you want to boot it now? [y/N]"
set /p "BOOT_NOW=Choice: "
if /I "%BOOT_NOW%"=="y" (
   call :log printc "Introduce the path to the executable:"
   set /p "EXE_PATH=Path: "
   if "%EXE_PATH%"=="" (
      call :log error "No exe path was provided."
      exit /b 1
   )
   if not exist "%EXE_PATH%" (
      call :log error "The path \"%EXE_PATH%\" does not exist."
      exit /b 1
   )
   if exist "%ROOT_DIR%\init.bat" (
      call :log info "Booting GTA VI using: %EXE_PATH%"
      call "%ROOT_DIR%\init.bat" -b "%EXE_PATH%"
      exit /b %ERRORLEVEL%
   )
   call :log error "init.bat not found in %ROOT_DIR%."
   exit /b 1
)

call :log info "Skipping boot."
exit /b 0

:log
set "_LVL=%~1"
set "_TXT=%~2"
if exist "%HELPER%" (
   call "%HELPER%" "%_LVL%" "%_TXT%"
) else (
   echo [%_LVL%] %_TXT%
)
exit /b 0

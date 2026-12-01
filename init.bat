@echo off
setlocal EnableExtensions DisableDelayedExpansion

set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"

set "HELPER=%ROOT_DIR%\scripts\helper.bat"
if not exist "%HELPER%" (
    echo Could not load helper, exiting
    exit /b 255
)

rem !! Set the path to your game folder or executable if not passed as the second argument
set "GAME_EXE="
set "ORIGIN=https://github.com/BasGame1/gta6pc.git"
set "INSTALL_MARKER=%ROOT_DIR%\logs\installed"

call "%HELPER%" banner

set "ARG1=%~1"
set "ARG2=%~2"
if not "%ARG2%"=="" set "GAME_EXE=%ARG2%"

if "%ARG1%"=="" goto :default_flow
if /I "%ARG1%"=="-h" goto :help_menu
if /I "%ARG1%"=="--help" goto :help_menu
if /I "%ARG1%"=="h" goto :help_menu
if /I "%ARG1%"=="help" goto :help_menu

if /I "%ARG1%"=="-i" goto :install_cmd
if /I "%ARG1%"=="--install" goto :install_cmd
if /I "%ARG1%"=="i" goto :install_cmd
if /I "%ARG1%"=="install" goto :install_cmd

if /I "%ARG1%"=="-b" goto :boot_cmd
if /I "%ARG1%"=="--boot" goto :boot_cmd
if /I "%ARG1%"=="b" goto :boot_cmd
if /I "%ARG1%"=="boot" goto :boot_cmd

if /I "%ARG1%"=="-u" goto :update_cmd
if /I "%ARG1%"=="--update" goto :update_cmd
if /I "%ARG1%"=="u" goto :update_cmd
if /I "%ARG1%"=="update" goto :update_cmd

goto :help_menu

:help_menu
call "%HELPER%" printc "---HELP MENU---"
call "%HELPER%" printc "USAGE: init.bat [-i|-u|-b|-h] [game_path]"
call "%HELPER%" printc "-i, --install   Installs submodules, fetches D3D12 SDK, and compiles"
call "%HELPER%" printc "-b, --boot      Boots the game on Windows (requires game path as 2nd arg or GAME_EXE)"
call "%HELPER%" printc "-u, --update    Updates the repository and submodules"
call "%HELPER%" printc "-h, --help      Shows this menu"
call "%HELPER%" printc "With no arguments: updates, installs if not yet installed, and boots"
exit /b 0

:default_flow
call "%HELPER%" info "No operation specified, running update, install check, and boot"
call :do_update
if errorlevel 1 exit /b 1

if exist "%INSTALL_MARKER%" (
    call "%HELPER%" info "Installation marker found, skipping install"
) else (
    call "%HELPER%" info "Installation marker not found, installing"
    call :do_install
    if errorlevel 1 exit /b 1
)

call :do_boot
exit /b %ERRORLEVEL%

:update_cmd
call :do_update
exit /b %ERRORLEVEL%

:install_cmd
call :do_install
exit /b %ERRORLEVEL%

:boot_cmd
call :do_boot
exit /b %ERRORLEVEL%

:do_update
call "%HELPER%" info "Updating project from %ORIGIN%"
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
call "%HELPER%" success "Project updated"
exit /b 0

:do_install
call "%HELPER%" info "Installing submodules, D3D12 SDK, and building leonida.exe"
git submodule update --init --recursive
if errorlevel 1 (
    call "%HELPER%" error "Submodule initialization failed"
    exit /b 1
)

if exist "%ROOT_DIR%\d3d12\Get-D3D12.cmd" (
    pushd "%ROOT_DIR%\d3d12"
    call Get-D3D12.cmd
    if errorlevel 1 (
        popd
        call "%HELPER%" error "Get-D3D12.cmd failed"
        exit /b 1
    )
    popd
)

rustup target add x86_64-pc-windows-msvc >nul 2>nul
cargo build --manifest-path "%ROOT_DIR%\d3d12\Cargo.toml" --release --locked --bin leonida
if errorlevel 1 (
    call "%HELPER%" error "Cargo release build for leonida failed"
    exit /b 1
)

if not exist "%ROOT_DIR%\logs" mkdir "%ROOT_DIR%\logs"
type nul > "%INSTALL_MARKER%"
call "%HELPER%" success "Install completed"
exit /b 0

:do_boot
if "%GAME_EXE%"=="" (
    call "%HELPER%" error "No exe path was provided. Pass it as the second argument: init.bat -b \"C:\path\to\game\""
    exit /b 1
)

call "%HELPER%" info "Booting GTA VI on Windows using: %GAME_EXE%"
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

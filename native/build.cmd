@echo off
setlocal
set "world_target=%~1"
set "world_godot=%~2"
if not defined world_target set "world_target=windows"
if not defined world_godot set "world_godot=%~dp0..\.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if /i "%world_target%"=="windows" goto prepare
if /i "%world_target%"=="web" goto prepare
echo Usage: native\build.cmd [windows^|web] [path-to-Godot-console.exe]
exit /b 1

:prepare
set "world_build=%~dp0..\.godot\world-native"
set "world_bin=%~dp0bin"
if not exist "%world_build%" mkdir "%world_build%" || exit /b 1
if not exist "%world_bin%" mkdir "%world_bin%" || exit /b 1
pushd "%world_build%" || exit /b 1
"%world_godot%" --headless --log-file "%world_build%\godot.log" --dump-gdextension-interface
if errorlevel 1 goto failure
if /i "%world_target%"=="web" goto web

cl.exe /nologo /std:c++17 /O2 /MT /LD /I"%world_build%" "%~dp0world_rules.cpp" "%~dp0world_extension.cpp" /link /OUT:"%world_bin%\ashen_world.dll"
if errorlevel 1 goto failure
goto done

:web
call em++ -std=c++17 -O2 -I"%world_build%" "%~dp0world_rules.cpp" "%~dp0world_extension.cpp" --no-entry -sSIDE_MODULE=2 -Wl,--export=ashen_world_init -o "%world_bin%\ashen_world.wasm"
if errorlevel 1 goto failure

:done
popd
exit /b 0

:failure
popd
exit /b 1

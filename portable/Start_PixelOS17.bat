@echo off
setlocal enabledelayedexpansion

:: Zero-Install Portable Root Resolution
set "VM_ROOT=%~dp0"
if "%VM_ROOT:~-1%"=="\" set "VM_ROOT=%VM_ROOT:~0,-1%"

set "ANDROID_SDK_ROOT=%VM_ROOT%"
set "ANDROID_SDK_HOME=%VM_ROOT%\data"
set "ANDROID_AVD_HOME=%VM_ROOT%\avd"
set "ANDROID_EMULATOR_HOME=%VM_ROOT%\data\.android"
set "EMU_DIR=%VM_ROOT%\emulator"
set "QEMU_EXE=%EMU_DIR%\qemu\windows-x86_64\qemu-system-aarch64-headless.exe"
if not exist "%QEMU_EXE%" set "QEMU_EXE=%EMU_DIR%\qemu\windows-x86_64\qemu-system-aarch64.exe"
set "ADB_EXE=%EMU_DIR%\platform-tools\adb.exe"
set "KSU_APK=%VM_ROOT%\tools\apk\KernelSU.apk"
set "ROM_DIR=%VM_ROOT%\rom_data"

if "%~1"=="--post-boot" goto :post_boot

:: Parse optional runtime switches: --stock, --safe, --turbo, --angle, --swiftshader
set "USE_STOCK=0"
set "GPU_MODE=__GPU_BACKEND__"
set "QEMU_EXTRA=__QEMU_TCG_FLAGS__"
for %%A in (%*) do (
    if /i "%%~A"=="--stock" set "USE_STOCK=1"
    if /i "%%~A"=="--safe" set "QEMU_EXTRA=-qemu -machine type=ranchu -accel tcg,thread=single -no-reboot"
    if /i "%%~A"=="--turbo" set "QEMU_EXTRA=-qemu -machine type=ranchu -cpu max -accel tcg,thread=multi -no-reboot"
    if /i "%%~A"=="--angle" set "GPU_MODE=angle_indirect"
    if /i "%%~A"=="--swiftshader" set "GPU_MODE=swiftshader_indirect"
)

set "RAMDISK_IMG=%ROM_DIR%\ramdisk_ksu.img"
set "BOOT_TAG=KernelSU"
if "%USE_STOCK%"=="1" (
    set "RAMDISK_IMG=%ROM_DIR%\ramdisk_stock.img"
    set "BOOT_TAG=Stock"
)
if not exist "%RAMDISK_IMG%" (
    if exist "%ROM_DIR%\ramdisk_stock.img" (
        set "RAMDISK_IMG=%ROM_DIR%\ramdisk_stock.img"
        set "BOOT_TAG=Stock"
    ) else if exist "%ROM_DIR%\ramdisk.img" (
        set "RAMDISK_IMG=%ROM_DIR%\ramdisk.img"
        set "BOOT_TAG=Fallback"
    )
)

if not exist "%ANDROID_SDK_HOME%\.android" mkdir "%ANDROID_SDK_HOME%\.android"
if not exist "%ANDROID_AVD_HOME%\PixelOS17.avd" mkdir "%ANDROID_AVD_HOME%\PixelOS17.avd"

:: Detect guest API level dynamically from rom_data\build.prop (fallback 37)
set "API_LEVEL=37"
if exist "%ROM_DIR%\build.prop" (
    for /f "tokens=2 delims==" %%A in ('findstr /b "ro.build.version.sdk=" "%ROM_DIR%\build.prop" 2^>nul') do set "API_LEVEL=%%A"
)

:: Keep PixelOS17.ini portable across any Windows drive/folder
(
    echo avd.ini.encoding=UTF-8
    echo path=%ANDROID_AVD_HOME%\PixelOS17.avd
    echo path.rel=PixelOS17.avd
    echo target=android-%API_LEVEL%
) > "%ANDROID_AVD_HOME%\PixelOS17.ini"

if not exist "%QEMU_EXE%" (
    echo [ERROR] Missing qemu-system-aarch64 executable at "%QEMU_EXE%"
    pause
    exit /b 1
)

echo ============================================================================
echo   Portable Android VM __VM_DISPLAY_NAME__ (QEMU ARM64 + %BOOT_TAG%)
echo   Host Target: i5-3475S + Intel HD 4000 (0x0162) ^| __VM_CORES__ Cores / __VM_MEMORY_MB__ MB ^| GPU: %GPU_MODE% ^| API %API_LEVEL%
echo   Options: --stock ^| --safe ^| --turbo ^| --angle ^| --swiftshader
echo ============================================================================
echo.

:: Configure GPU backend DLLs cleanly without cross-shadowing in qemu\windows-x86_64
set "QEMU_DIR=%EMU_DIR%\qemu\windows-x86_64"
set "LIB64_DIR=%EMU_DIR%\lib64"
set "QT_LIB_DIR=%LIB64_DIR%\qt\lib"
set "QT_PLUGINS_DIR=%LIB64_DIR%\qt\plugins"
set "SWIFT_DIR=%LIB64_DIR%\gles_swiftshader"
set "ANGLE_DIR=%LIB64_DIR%\gles_angle"

set "ANDROID_EMULATOR_LAUNCHER_DIR=%EMU_DIR%"
set "ANDROID_EMU_ENABLE_CRASH_REPORTING=0"
set "QT_QPA_PLATFORM_PLUGIN_PATH=%QT_PLUGINS_DIR%"
set "QT_PLUGIN_PATH=%QT_PLUGINS_DIR%"
set "QT_LOGGING_RULES=default.warning=false"
set "QT_OPENGL=software"
set "QMLSCENE_DEVICE=softwarecontext"

if /i "%GPU_MODE%"=="angle_indirect" (
    if exist "%QEMU_DIR%" (
        del /f /q "%QEMU_DIR%\libEGL.dll" "%QEMU_DIR%\libGLESv2.dll" "%QEMU_DIR%\libGLES_CM.dll" >nul 2>&1
        if exist "%ANGLE_DIR%\libEGL.dll" copy /Y "%ANGLE_DIR%\libEGL.dll" "%QEMU_DIR%\libEGL.dll" >nul 2>&1
        if exist "%ANGLE_DIR%\libGLESv2.dll" copy /Y "%ANGLE_DIR%\libGLESv2.dll" "%QEMU_DIR%\libGLESv2.dll" >nul 2>&1
        if exist "%ANGLE_DIR%\d3dcompiler_47.dll" copy /Y "%ANGLE_DIR%\d3dcompiler_47.dll" "%QEMU_DIR%\d3dcompiler_47.dll" >nul 2>&1
    )
    set "PATH=%ANGLE_DIR%;%QT_LIB_DIR%;%LIB64_DIR%;%QEMU_DIR%;%EMU_DIR%;%PATH%"
) else (
    if exist "%QEMU_DIR%" (
        del /f /q "%QEMU_DIR%\d3dcompiler_47.dll" >nul 2>&1
        if exist "%SWIFT_DIR%\libEGL.dll" copy /Y "%SWIFT_DIR%\libEGL.dll" "%QEMU_DIR%\libEGL.dll" >nul 2>&1
        if exist "%SWIFT_DIR%\libGLESv2.dll" copy /Y "%SWIFT_DIR%\libGLESv2.dll" "%QEMU_DIR%\libGLESv2.dll" >nul 2>&1
        if exist "%SWIFT_DIR%\libGLES_CM.dll" copy /Y "%SWIFT_DIR%\libGLES_CM.dll" "%QEMU_DIR%\libGLES_CM.dll" >nul 2>&1
    )
    set "PATH=%SWIFT_DIR%;%QT_LIB_DIR%;%LIB64_DIR%;%QEMU_DIR%;%EMU_DIR%;%PATH%"
)

:: One-time NTFS transparent compression to save ~4GB disk space on Windows
if not exist "%ROM_DIR%\.ntfs_compacted" (
    echo [STORAGE] Running first-boot NTFS compression on system.img and userdata.img...
    if exist "%ROM_DIR%\system.img" compact /c "%ROM_DIR%\system.img" >nul 2>&1
    if exist "%ROM_DIR%\userdata.img" compact /c "%ROM_DIR%\userdata.img" >nul 2>&1
    echo compacted>"%ROM_DIR%\.ntfs_compacted"
)

:: Clean stale AVD running locks from previous crashed launches
if exist "%LOCALAPPDATA%\Temp\avd\running" (
    tasklist /fi "imagename eq qemu-system-aarch64*" 2>nul | find /i "qemu-system-aarch64" >nul
    if errorlevel 1 del /f /q "%LOCALAPPDATA%\Temp\avd\running\*" >nul 2>&1
)

:: Ensure ADB daemon on port 5037 is alive before emulator launch
if exist "%ADB_EXE%" (
    echo [ADB] Starting ADB server on port 5037...
    "%ADB_EXE%" start-server >nul 2>&1
    start "" /b cmd /c ""%~f0" --post-boot %BOOT_TAG%"
)

:: Sync encryptionkey.img and cache.img into AVD folder so avdInfo_getDevicePath computes androidboot.boot_devices=a003600.virtio_mmio
if exist "%ROM_DIR%\encryptionkey.img" if not exist "%ANDROID_AVD_HOME%\PixelOS17.avd\encryptionkey.img" copy /Y "%ROM_DIR%\encryptionkey.img" "%ANDROID_AVD_HOME%\PixelOS17.avd\encryptionkey.img" >nul 2>&1
if exist "%ROM_DIR%\cache.img" if not exist "%ANDROID_AVD_HOME%\PixelOS17.avd\cache.img" copy /Y "%ROM_DIR%\cache.img" "%ANDROID_AVD_HOME%\PixelOS17.avd\cache.img" >nul 2>&1

set ENC_ARG=
if exist "%ANDROID_AVD_HOME%\PixelOS17.avd\encryptionkey.img" (
    set "ENC_ARG=-encryption-key "%ANDROID_AVD_HOME%\PixelOS17.avd\encryptionkey.img""
) else if exist "%ROM_DIR%\encryptionkey.img" (
    set "ENC_ARG=-encryption-key "%ROM_DIR%\encryptionkey.img""
)

set CACHE_ARG=-no-cache
if exist "%ANDROID_AVD_HOME%\PixelOS17.avd\cache.img" set "CACHE_ARG=-cache "%ANDROID_AVD_HOME%\PixelOS17.avd\cache.img""

"%QEMU_EXE%" ^
  -avd PixelOS17 ^
  -sysdir "%ROM_DIR%" ^
  -kernel "%ROM_DIR%\kernel-ranchu" ^
  -ramdisk "%RAMDISK_IMG%" ^
  -system "%ROM_DIR%\system.img" ^
  -vendor "%ROM_DIR%\vendor.img" ^
  %ENC_ARG% ^
  -data "%ROM_DIR%\userdata.img" ^
  %CACHE_ARG% ^
  -cores __VM_CORES__ ^
  -memory __VM_MEMORY_MB__ ^
  -gpu %GPU_MODE% ^
  -accel off ^
  -feature __QEMU_FEATURE_FLAGS__ ^
  -dns-server 8.8.8.8,1.1.1.1 ^
  -no-snapshot -no-snapshot-save -no-snapshot-load ^
  -show-kernel -verbose -selinux permissive -no-window ^
  __NO_ANIM_FLAGS__ ^
  %QEMU_EXTRA%

goto :eof

:post_boot
set "POST_BOOT_TAG=%~2"
"%ADB_EXE%" wait-for-device >nul 2>&1
set /a RETRIES=0
:wait_boot_loop
set "BOOT_VAL="
for /f "delims=" %%A in ('"%ADB_EXE%" shell getprop sys.boot_completed 2^>nul') do set "BOOT_VAL=%%A"
if "%BOOT_VAL%"=="1" goto :boot_ready
set /a RETRIES+=1
if %RETRIES% GEQ 360 exit /b 0
timeout /t 2 /nobreak >nul
goto :wait_boot_loop

:boot_ready
if /i "%POST_BOOT_TAG%"=="KernelSU" (
    if exist "%KSU_APK%" "%ADB_EXE%" install -r -d "%KSU_APK%" >nul 2>&1
    "%ADB_EXE%" shell su -c id 2>nul | findstr /i "uid=0" >nul
    if errorlevel 1 (
        echo [POST-BOOT] KernelSU APK synced ^(grant ADB shell in KernelSU Manager if needed^).
    ) else (
        echo [POST-BOOT] KernelSU root verified ^(uid=0^) and Manager installed.
    )
)
"%ADB_EXE%" shell settings put global window_animation_scale __ANIM_SCALE__ >nul 2>&1
"%ADB_EXE%" shell settings put global transition_animation_scale __ANIM_SCALE__ >nul 2>&1
"%ADB_EXE%" shell settings put global animator_duration_scale __ANIM_SCALE__ >nul 2>&1
echo [POST-BOOT] Animation scale set to __ANIM_SCALE__x.
exit /b 0

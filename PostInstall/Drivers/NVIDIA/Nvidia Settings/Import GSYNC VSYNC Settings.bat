@echo off
echo Global NVIDIA changes. Export your current profiles in Profile Inspector first.
choice /C YN /N /M "Backup complete and ready to import [Y/N]? "
if not "%errorlevel%"=="1" exit /b 1
"%~dp0nvidiaProfileInspector.exe" "%~dp0GSYNC VSYNC Profile.nip"

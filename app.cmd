@echo off
cd /d "%~dp0mobile"
flutter run -d chrome --no-web-resources-cdn
pause

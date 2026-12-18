@echo off
rem Запуск игры X-Monkey & TOBOT без окна редактора (на весь экран).
rem Сначала один раз откройте XMonkeyTobot.uproject, чтобы Unreal всё собрал и импортировал модели.
chcp 65001 >nul
set PROJ=%~dp0XMonkeyTobot.uproject
for %%V in (5.8 5.7 5.6) do (
  if exist "C:\Program Files\Epic Games\UE_%%V\Engine\Binaries\Win64\UnrealEditor.exe" (
    start "" "C:\Program Files\Epic Games\UE_%%V\Engine\Binaries\Win64\UnrealEditor.exe" "%PROJ%" -game -windowed=0 -log=XMT.log
    exit /b
  )
)
echo Не найден Unreal Engine в C:\Program Files\Epic Games. Откройте XMonkeyTobot.uproject двойным щелчком.
pause

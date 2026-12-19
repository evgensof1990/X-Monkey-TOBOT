@echo off
rem Запуск игры X-Monkey & TOBOT без окна редактора (на весь экран).
rem Сначала один раз откройте XMonkeyTobot.uproject, чтобы Unreal всё собрал и импортировал модели.
chcp 65001 >nul
set PROJ=%~dp0XMonkeyTobot.uproject
for %%R in ("%USERPROFILE%\Epic Games" "C:\Program Files\Epic Games" "D:\Epic Games" "D:\Program Files\Epic Games") do (
  for %%V in (5.9 5.8 5.7) do (
    if exist "%%~R\UE_%%V\Engine\Binaries\Win64\UnrealEditor.exe" (
      start "" "%%~R\UE_%%V\Engine\Binaries\Win64\UnrealEditor.exe" "%PROJ%" -game -log=XMT.log
      exit /b
    )
  )
)
echo Не найден Unreal Engine. Откройте XMonkeyTobot.uproject двойным щелчком.
pause

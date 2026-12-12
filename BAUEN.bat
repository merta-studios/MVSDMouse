@echo off
setlocal DisableDelayedExpansion
pushd "%~dp0"
title MVSD Maus - EXE bauen

echo.
echo  MVSD MAUS - BUILDPAKET 2.2
echo  ========================
echo  Baut eine eigenstaendige 64-Bit-EXE fuer Windows 11.
echo  Keine Installation, keine Adminrechte, kein Download beim Bauen.
echo.

if not exist "Werkzeuge\Ahk2Exe.exe" goto :missing
if not exist "Werkzeuge\AutoHotkey64.exe" goto :missing
if not exist "Quellcode\MVSD-Maus.ahk" goto :missing
if not exist "Quellcode\Lib\Modus.ahk" goto :missing
if not exist "Quellcode\Lib\Design.ahk" goto :missing
if not exist "Quellcode\Lib\Emote.ahk" goto :missing
if not exist "Quellcode\App.ico" goto :missing

if exist "MVSD-Maus.neu.exe" del /q "MVSD-Maus.neu.exe" >nul 2>&1
if exist "MVSD-Maus.neu.exe" goto :inuse

echo  [1/2] Kompiliere mit dem offiziellen Ahk2Exe-Compiler ...
"%~dp0Werkzeuge\Ahk2Exe.exe" /in "%~dp0Quellcode\MVSD-Maus.ahk" /out "%~dp0MVSD-Maus.neu.exe" /base "%~dp0Werkzeuge\AutoHotkey64.exe" /icon "%~dp0Quellcode\App.ico" /compress 0 /silent verbose
if errorlevel 1 goto :failed
if not exist "MVSD-Maus.neu.exe" goto :failed

echo  [2/2] Schreibe MVSD-Maus.exe ...
move /y "MVSD-Maus.neu.exe" "MVSD-Maus.exe" >nul
if errorlevel 1 goto :inuse

echo.
echo  FERTIG: "%~dp0MVSD-Maus.exe"
echo.
echo  Jetzt MVSD-Maus.exe doppelklicken und im Fenster
echo  "Modul aktivieren und Autostart einschalten" waehlen.
echo  Erst diese Auswahl installiert die persoenliche Kopie und den Autostart.
echo  Details stehen in LIES-MICH.html.
set "BUILD_RESULT=0"
goto :done

:missing
echo.
echo  FEHLER: Eine Datei fehlt. Bitte die gesamte ZIP ueber
echo  "Alle extrahieren" entpacken und BAUEN.bat dort starten.
set "BUILD_RESULT=1"
goto :done

:inuse
echo.
echo  FEHLER: Die EXE ist in Benutzung oder der Ordner ist nicht beschreibbar.
echo  Ein offenes MVSD-Maus-Einstellungsfenster schliessen bzw. das Modul
echo  deaktivieren. Danach erneut bauen. Keine Schutzfunktionen abschalten.
set "BUILD_RESULT=2"
goto :done

:failed
echo.
echo  FEHLER: Der Compiler konnte die EXE nicht bauen.
echo  Bitte die Meldung oben notieren. Virenschutz nicht deaktivieren
echo  und die BAT nicht als Administrator starten.
set "BUILD_RESULT=3"

:done
echo.
if /i not "%~1"=="/ohne-pause" pause
popd
endlocal & exit /b %BUILD_RESULT%

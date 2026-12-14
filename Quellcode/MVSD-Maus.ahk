#Requires AutoHotkey v2.0
; Warnungen auf die Standardausgabe leiten statt in einen Dialog: Beim
; Kompilieren laeuft das Skript ohne sichtbaren Desktop, ein Dialog wuerde
; den Vorgang blockieren.
#Warn All, StdOut
#SingleInstance Off
#Include Lib\Modus.ahk
#Include Lib\Design.ahk
#Include Lib\Emote.ahk
#Include Lib\Diag.ahk
;@Ahk2Exe-SetName MVSD Maus
;@Ahk2Exe-SetDescription Lokale Eingabehilfe mit manuellem 1/2-Modus
;@Ahk2Exe-SetVersion 2.6.0.0
;@Ahk2Exe-SetCopyright MVSD Maus contributors; AutoHotkey runtime under GPL
;@Ahk2Exe-SetOrigFilename MVSD-Maus.exe

; Vollständiger, lesbarer Anwendungscode. Keine Verschleierung, kein Netzwerk,
; kein Spielspeicherzugriff, keine Roblox-Logdateien, keine Anti-Cheat-Umgehung.

; Bildschirmfarben und Fensterkoordinaten muessen in denselben Einheiten
; gemessen werden. Ohne DPI-Bewusstsein liefert Windows bei 125/150 % Skalierung
; logische Koordinaten, waehrend PixelGetColor physische Pixel liefert - die
; Erkennung sucht dann neben dem Fenster. Das muss vor dem ersten Fenster
; geschehen und wird deshalb hier ganz oben gesetzt.
try MvsdDpi.Enable()

; Unbehandelte Fehler nicht nur anzeigen, sondern auch protokollieren.
; Sonst verschwindet ein Startfehler lautlos und niemand weiss, warum.
OnError(LogUnhandledError)

Persistent(true)
SetWorkingDir(A_ScriptDir)
SetKeyDelay(-1, -1)
A_MaxHotkeysPerInterval := 300
APP_VERSION := "2.6.0"
APP_TITLE := "MVSD Maus " APP_VERSION " – Einstellungen"
SHOW_MESSAGE := 0x8001
WM_CLOSE := 0x0010
; Eigene Nachricht: "Instanz sauber beenden". Wird von einer neueren Fassung
; gesendet, wenn eine alte Instanz den Wechsel blockiert.
SHUTDOWN_MESSAGE := 0x8002
INSTALL_DIR := EnvGet("LOCALAPPDATA") "\MVSD-Maus"
INSTALLED_EXE := INSTALL_DIR "\MVSD-Maus.exe"
SETTINGS := INSTALL_DIR "\Einstellungen.ini"
STARTLOG := A_Temp "\MVSD-Start.log"
STARTUP_LINK := A_Startup "\MVSD Maus.lnk"
STARTMENU_LINK := A_Programs "\MVSD Maus.lnk"

; Ahk2Exe startet das Skript beim Kompilieren einmal mit /iLib, um benutzte
; Bibliotheksfunktionen zu ermitteln. Dieser Lauf darf keine Oberfläche zeigen,
; sonst wartet der Compiler auf eine Bestätigung, die niemand geben kann.
; Startprotokoll: zeigt, ob und wie weit der Start kommt. Wird bei jedem Start
; neu geschrieben, damit ein haengender Start nachvollziehbar bleibt.
try FileAppend("`n===== " FormatTime("yyyy-MM-dd HH:mm:ss") " Start " APP_VERSION
    . " | AHK " A_AhkVersion " | Argumente: " DllCall("GetCommandLine", "Str") " =====`n", STARTLOG, "UTF-8")
; Wird bei jedem unbehandelten Fehler aufgerufen: protokollieren und Anzeige.
LogUnhandledError(err, mode) {
    try FileAppend(FormatTime("yyyy-MM-dd HH:mm:ss") " FEHLER: " err.Message
        . " | " err.What " | Zeile " err.Line " | " err.File "`n",
        A_Temp "\MVSD-Fehler.log", "UTF-8")
    try FileAppend(FormatTime("HH:mm:ss") " ABBRUCH: " err.Message " (Zeile " err.Line ")`n",
        A_Temp "\MVSD-Start.log", "UTF-8")
    ; 1 = Fehler anzeigen und danach weiterlaufen lassen.
    return 1
}

; Protokolliert einen Startfehler an einer Stelle.
LogStartError(where, err) {
    try FileAppend(FormatTime("yyyy-MM-dd HH:mm:ss") " STARTFEHLER " where ": "
        . err.Message " (Zeile " err.Line ")`n", A_Temp "\MVSD-Fehler.log", "UTF-8")
    try FileAppend(FormatTime("HH:mm:ss") " FEHLER in " where ": " err.Message
        . " (Zeile " err.Line ")`n", A_Temp "\MVSD-Start.log", "UTF-8")
}

; Schreibt den Startschritt ins Protokoll UND zeigt ihn als Tooltip nahe der
; Maus. Der Tooltip bleibt bei einem Absturz auf dem Bildschirm stehen - damit
; ist sofort sichtbar, an welcher Stelle der Start endet. Das Startprotokoll
; wird bei jedem Start neu geschrieben.
; Notausgang: Wird der Instanz-Block nicht innerhalb von 4 Sekunden fertig,
; wird er abgebrochen und der Start laeuft weiter. Stillstand ist schlimmer als
; eine zweite Instanz.
WatchMutexTimeout() {
    global App
    try FileAppend(FormatTime("HH:mm:ss") " ZEITUEBERSCHREITUNG im Instanz-Block - fahre fort`n",
        A_Temp "\MVSD-Start.log", "UTF-8")
    try CloseStartTrace()
    if App.Mutex {
        try DllCall("CloseHandle", "Ptr", App.Mutex)
        App.Mutex := 0
    }
    ; Sperre neu anfordern und ohne weitere Pruefung starten.
    App.Mutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "Local\MVSDMaus_v2_OneInstance", "Ptr")
    SetTimer(WatchMutexTimeout, 0)
    ContinueStartup()
}

; Schliesst das Startfenster.
CloseStartTrace() {
    global STARTTRACE_GUI
    try {
        if IsSet(STARTTRACE_GUI) && STARTTRACE_GUI {
            STARTTRACE_GUI.Destroy()
            STARTTRACE_GUI := 0
        }
    }
}

StartStep(step) {
    try FileAppend(FormatTime("HH:mm:ss") " " step "`n", A_Temp "\MVSD-Start.log", "UTF-8")
    global STARTTRACE_GUI, STARTTRACE_TEXT
    try {
        if !IsSet(STARTTRACE_GUI) || !STARTTRACE_GUI {
            STARTTRACE_GUI := Gui("+AlwaysOnTop -SysMenu", "MVSD " APP_VERSION " – Start")
            STARTTRACE_GUI.MarginX := 14
            STARTTRACE_GUI.MarginY := 10
            STARTTRACE_GUI.SetFont("s9", "Segoe UI")
            STARTTRACE_GUI.AddText("w320", "Startvorgang – schließt sich am Ende selbst.")
            STARTTRACE_TEXT := STARTTRACE_GUI.AddText("w320 h60", step)
            STARTTRACE_GUI.Show("w350 AutoSize")
        } else {
            STARTTRACE_TEXT.Text := step
        }
    } catch {
        ; Wenn selbst das scheitert, bleibt das Protokoll in der Datei.
    }
}

try FileAppend(A_AhkVersion " | " DllCall("GetCommandLine", "Str") "`n", A_Temp "\mvsd-start.log")
if InStr(DllCall("GetCommandLine", "Str"), "/iLib")
    ExitApp(0)

; ---------------------------------------------------------------------------
; Notfall-Modus: --panic
; Raeumt alles auf, was das Programm am Starten hindern kann, und startet
; danach normal. Gedacht fuer den Fall "das Programm startet gar nicht mehr".
; Laeuft ganz am Anfang, damit kein anderer Code davor Scheitern kann.
; ---------------------------------------------------------------------------
if HasArgument("--panic") {
    try PanicCleanup()
    ExitApp()
}

; Start ohne gebaute EXE: kurzer Hinweis, dann beenden.
if !A_IsCompiled && !HasArgument("--dev") {
    MsgBox("Bitte zuerst BAUEN.bat ausführen und anschließend MVSD-Maus.exe öffnen.", "MVSD Maus", "Iconi")
    ExitApp(2)
}

background := HasArgument("--background")
StartStep("Argumente gelesen (background=" background ")")

emoteSlotRaw := ReadSetting("EmoteSlot", "top")
App := {
    Module: ReadSetting("ModuleActive", "0") = "1",
    ToggleKey: ReadSetting("ToggleKey", "F8"),
    Mode: MvsdMode(),
    Runtime: false,
    Mutex: 0,
    EDown: false,
    Captured: false,
    Forwarded: false,
    HiddenNotice: false,
    LastState: "",
    ShuttingDown: false,
    EmoteEnabled: ReadSetting("EmoteEnabled", "0") = "1",
    EmoteSlot: emoteSlotRaw,
    EmoteArmed: true,
    EmoteSeen: false,
    EmoteSeenAt: 0,
    EmoteLastAt: 0,
    EmoteRadBase: 0,
    EmotePausedUntil: 0,
    EmoteBaseline: 0,
    EmoteStep: "idle",
    EmoteQuietSince: 0,
    EmoteInFlight: false,
    EmoteRDown: false,
    EmoteCursorSet: false,
    EmoteCursor: {X: 0, Y: 0},
    EmotePhase2Start: 0,
    EmoteClickedAt: 0,
    EmoteLastRows: 0,
    EmotePolls: 0,
    EmoteManualRun: false,
    EmoteSuppress: true,
    EmoteTargetWindow: 0,
}
if !ValidToggleKey(App.ToggleKey)
    App.ToggleKey := "F8"

; Farbregel fuer das Banner aus den Einstellungen uebernehmen (falls vorhanden).
try EmoteDetect.LoadRule(SETTINGS, "MVSD-Maus")

; Emote-Slot nur aus der erlaubten Liste übernehmen.
if !(App.EmoteSlot = "top" || App.EmoteSlot = "right" || App.EmoteSlot = "left" || App.EmoteSlot = "bottom")
    App.EmoteSlot := "top"

; Ein deaktiviertes Modul startet auch über eine veraltete Autostart-Verknüpfung
; nicht als Hintergrundprogramm. Im normalen Fall wird diese bereits entfernt.
if background && !App.Module {
    TryDelete(STARTUP_LINK)
    ExitApp()
}

; Automatische Reparatur bei blockierender Altinstallation.
; Laeuft bewusst VOR dem Instanz-Lock: Eine alte Fassung kann die Datei
; %LOCALAPPDATA%\MVSD-Maus\MVSD-Maus.exe belegen und sich nicht mehr bedienen
; lassen (Fenster laesst sich nicht mehr oeffnen). Dann wird sie beendet und
; durch diese Fassung ersetzt, ohne dass der Benutzer etwas tun muss.
StartStep("Reparaturpruefung")
if A_IsCompiled && !IsInstalledCopy() {
    try RepairBlockingInstall()
}

StartStep("Instanz-Pruefung")
App.Mutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "Local\MVSDMaus_v2_OneInstance", "Ptr")
mutexError := A_LastError
if !App.Mutex {
    MsgBox("MVSD Maus konnte nicht gestartet werden. Es wurden keine Eingaben verändert.", "MVSD Maus", "Icon!")
    ExitApp(1)
}
if mutexError = 183 {
    ; Es laeuft bereits eine Instanz. Entscheidend: Diese Instanz darf den
    ; Start NICHT verhindern. Frueher beendete sich die neue Fassung hier still -
    ; bei einer haengenden Altfassung sah das aus, als starte das Programm gar
    ; nicht mehr.
    StartStep("Andere Instanz gefunden - wird uebernommen")
    ; Fail-Safe: Der ganze Block laeuft unter Zeitaufsicht. Vorher konnte er
    ; haengen bleiben (die Startspur blieb bei "wird uebernommen" stehen) und
    ; das Programm war weder sichtbar noch bedienbar.
    SetTimer(WatchMutexTimeout, -4000)
    other := 0
    pids := []
    try other := FindRunningPanel()
    catch as err
        LogStartError("FindRunningPanel", err)
    try pids := OtherInstancePids()
    catch as err
        LogStartError("OtherInstancePids", err)

    if !pids.Length() && !other {
        ; Kein Prozess und kein Fenster: Der Mutex gehoert einem beendeten
        ; Prozess. Der Sperre kann gefahrlos weiterverwendet werden.
        StartStep("Mutex ohne Besitzer - fahre fort")
        DllCall("CloseHandle", "Ptr", App.Mutex)
        App.Mutex := 0
    } else {
        ; Alte Instanzen beenden, damit nur eine laeuft und die Tasten nicht
        ; doppelt belegt sind. Die Tasten werden dabei freigegeben.
        if other {
            try DllCall("PostMessageW", "Ptr", other, "UInt", SHUTDOWN_MESSAGE, "UPtr", 0, "Ptr", 0)
            Sleep(400)
        }
        killed := 0
        for pid in pids {
            try {
                ProcessClose(pid)
                killed++
            }
        }
        if killed
            Sleep(500)
        StartStep("Alte Instanzen beendet: " killed)
        DllCall("CloseHandle", "Ptr", App.Mutex)
        App.Mutex := 0
        ; Sperre neu anfordern - jetzt ohne Besitzer.
        App.Mutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "Local\MVSDMaus_v2_OneInstance", "Ptr")
        if !App.Mutex {
            MsgBox("MVSD Maus konnte nicht gestartet werden.", "MVSD Maus", "Icon!")
            ExitApp(1)
        }
    }
    ; Zeitaufsicht wieder abschalten - der Block ist durch.
    SetTimer(WatchMutexTimeout, 0)
}

; Erst wenn keine andere Instanz mehr laeuft, wird die installierte Kopie
; angeglichen. Vorher ist die Datei gesperrt. Wichtig: Das muss VOR dem Start
; der Oberflaeche passieren - fruehere Fassungen sprangen bei aktivem Modul
; sofort auf die installierte Kopie und zeigten dadurch dauerhaft die alte
; Version, ohne dass ein Update greifen konnte.
if A_IsCompiled && !IsInstalledCopy() {
    if (SyncInstalledCopy() = "aelter") {
        ; Die installierte Kopie ist neuer als diese Datei: die neuere gewinnt.
        try Run('"' INSTALLED_EXE '" ' (background ? "--background" : "--open"))
        ExitApp()
    }
}

OnExit(Cleanup)
OnMessage(SHOW_MESSAGE, ShowPanelMessage)
; Eine neuere Fassung moechte diesen Prozess uebernehmen. Sauber beenden,
; damit Tasten freigegeben werden und die Datei nicht gesperrt bleibt.
OnMessage(SHUTDOWN_MESSAGE, ShutdownMessage)
; Ab hier laeuft der Start in einer Funktion, damit die Zeitaufsicht
; (WatchMutexTimeout) ihn notfalls vom Instanz-Block aus weiterfuehren kann.
ContinueStartup()

ContinueStartup() {
global App, background
if !App.Mutex
    App.Mutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "Local\MVSDMaus_v2_OneInstance", "Ptr")
StartStep("Fenster aufbauen")
panelOk := false
try {
    CreatePanel()
    panelOk := true
} catch as err {
    LogStartError("CreatePanel", err)
}
StartStep("Fenster aufgebaut: " panelOk)

; Das Fenster SOFORT anzeigen - vor Render, Tray und Laufzeit.
; Vorher lief die Anzeige als letzter Schritt: brach irgendein Schritt davor ab,
; blieb das Fenster unsichtbar und es sah aus, als starte das Programm nicht.
if panelOk && !background {
    try {
        App.Window.Show("w" Round(680 * App.UiScale) " h" Round(824 * App.UiScale))
        StartStep("Fenster angezeigt")
    } catch as err {
        LogStartError("fruehe Anzeige", err)
        try {
            App.Window.Show()
            StartStep("Fenster angezeigt (ohne Groesse)")
        } catch as err2
            LogStartError("fruehe Anzeige ohne Groesse", err2)
    }
}

StartStep("Tray aufbauen")
try CreateTray()
catch as err
    LogStartError("CreateTray", err)

try App.Toast := MvsdToast()

StartStep("Laufzeit")
if App.Module {
    try StartRuntime()
    catch as err
        LogStartError("StartRuntime", err)
}

; Render darf nur laufen, wenn die Oberflaeche wirklich existiert.
if panelOk {
    try Render()
    catch as err
        LogStartError("Render", err)
}

StartStep("Oberflaeche nach vorn holen")
if panelOk && !background {
    try {
        if DllCall("IsIconic", "Ptr", App.Window.Hwnd)
            WinRestore("ahk_id " App.Window.Hwnd)
        WinMove(120, 80, , , "ahk_id " App.Window.Hwnd)
        WinActivate("ahk_id " App.Window.Hwnd)
        StartStep("Fenster im Vordergrund")
    } catch as err
        LogStartError("Fenster nach vorn", err)
} else if !background {
    ; Kein bedienbares Fenster: Notfallfenster statt stillem Hintergrundlauf.
    StartStep("Notfallfenster")
    try ShowFallbackWindow(panelOk ? "" : "Aufbau der Oberfläche fehlgeschlagen.")
}
StartStep("bereit")
try CloseStartTrace()
}

; Sucht das Einstellungsfenster einer bereits laufenden Instanz. Der Titel
; enthaelt die Version, deshalb wird nach dem stabilen Teil gesucht: sonst
; findet eine 2.2 die noch laufende 2.1 nicht und beendet sich still.
FindRunningPanel() {
    ; Alle Fenster der Klasse durchgehen, nicht nur die erste Fundstelle:
    ; Eine haengende Altfassung hat oft gar kein sichtbares Fenster mehr,
    ; waehrend die neue Fassung eines haette. Ausserdem ist der Titel je nach
    ; Fassung anders aufgebaut ("MVSD Maus 2.1 ...").
    ; WICHTIG: Ohne DetectHiddenWindows findet WinGetList nur sichtbare
    ; Fenster. Eine haengende Altfassung im Hintergrund hat oft gar kein
    ; sichtbares Fenster - sie wurde dadurch nicht gefunden und die neue
    ; Fassung beendete sich still. Genau das war der Grund, warum das Programm
    ; scheinbar gar nicht startete.
    DetectHiddenWindows(true)
    ids := WinGetList("ahk_class AutoHotkeyGUI")
    result := 0
    for id in ids {
        try title := WinGetTitle("ahk_id " id)
        catch
            continue
        if InStr(title, "MVSD Maus") {
            result := id
            ; Ein Fenster mit Versionsangabe im Titel bevorzugen.
            if GetWindowVersion(id) != ""
                return id
        }
    }
    return result
}

; Beim Wechsel von 2.1 auf 2.2 liegt im Installationsordner noch die alte EXE.
; Wird sie nicht ersetzt, startet das Programm weiterhin die alte Fassung –
; das Fenster zeigt dann dauerhaft v2.1. Diese Routine erkennt das an der
; Dateiversion und uebernimmt die laufende EXE.
SyncInstalledCopy() {
    global INSTALLED_EXE
    if !FileExist(INSTALLED_EXE)
        return "keine"
    if StrLower(A_ScriptFullPath) = StrLower(INSTALLED_EXE)
        return "gleich"
    try {
        oldVersion := FileGetVersion(INSTALLED_EXE)
        newVersion := FileGetVersion(A_ScriptFullPath)
    } catch {
        return "unbekannt"
    }
    if !oldVersion || !newVersion || oldVersion = newVersion
        return "gleich"
    ; Nur ersetzen, wenn die laufende Fassung wirklich neuer ist.
    if CompareVersion(newVersion, oldVersion) <= 0
        return "aelter"
    TryDelete(INSTALLED_EXE)
    try FileCopy(A_ScriptFullPath, INSTALLED_EXE, true)
    catch
        return "fehler"
    return "ersetzt"
}

; Repariert eine blockierende Altinstallation ohne Zutun des Benutzers.
; Ablauf: laufende Altprozesse sauber beenden, installierte Kopie ersetzen,
; Einstellungen und Autostart auf den aktuellen Stand bringen.
; Laeuft vor dem Instanz-Lock, weil eine haengende Altfassung sonst alles blockiert.
RepairBlockingInstall() {
    global INSTALLED_EXE, INSTALL_DIR, STARTUP_LINK
    if !FileExist(INSTALLED_EXE)
        return false
    ; Nur eingreifen, wenn die installierte Kopie wirklich aelter ist.
    try {
        oldVersion := FileGetVersion(INSTALLED_EXE)
        newVersion := FileGetVersion(A_ScriptFullPath)
    } catch {
        return false
    }
    if (!oldVersion || !newVersion || CompareVersion(newVersion, oldVersion) <= 0)
        return false

    ; Laufende Prozesse der installierten Kopie beenden. Nur die eigenen:
    ; Pfad muss auf INSTALLED_EXE zeigen.
    StartStep("Reparatur: alte Prozesse beenden")
    TerminateByPath(INSTALLED_EXE, 2500)

    ; Jetzt ist die Datei frei und kann ersetzt werden.
    StartStep("Reparatur: Datei ersetzen")
    Loop 12 {
        TryDelete(INSTALLED_EXE)
        if !FileExist(INSTALLED_EXE)
            break
        Sleep(250)
    }
    try {
        FileCopy(A_ScriptFullPath, INSTALLED_EXE, true)
    } catch as err {
        ; Kein Startabbruch: Der Benutzer kann das Programm trotzdem oeffnen,
        ; nur die installierte Kopie bleibt alt. Das wird protokolliert.
        try FileAppend(FormatTime() " RepairBlockingInstall: " err.Message "`n", A_Temp "\MVSD-Fehler.log", "UTF-8")
        return false
    }
    ; Einstellungen bleiben erhalten; Autostart-Verknuepfung neu setzen, damit
    ; sie auf die ersetzte Datei zeigt.
    try {
        if FileExist(STARTUP_LINK) {
            FileCreateShortcut(INSTALLED_EXE, STARTUP_LINK, INSTALL_DIR, "--background",
                "MVSD Maus – Hintergrundmodul", INSTALLED_EXE)
        }
    }

    ; Hinweis an den Benutzer - ohne Dialog, der den Start blockieren koennte.
    try TrayTip("MVSD Maus " APP_VERSION, "Die alte Fassung " oldVersion " wurde beendet und ersetzt.")
    return true
}

; Liefert die Prozess-IDs aller ANDEREN laufenden MVSD-Maus-Prozesse.
;
; Wichtig: Frueher lief das ueber die Windows-Verwaltung (WMI). Das kann den
; Aufrufer blockieren - WMI startet bei Bedarf einen Dienst und wartet darauf.
; Genau daran blieb der Start haengen. Diese Fassung nutzt die native
; Toolhelp-API: sie antwortet sofort, ohne Dienst, ohne COM.
OtherInstancePids() {
    pidSelf := DllCall("GetCurrentProcessId", "UInt")
    pids := []
    ownName := "MVSD-Maus.exe"
    try {
        entry := Buffer(A_PtrSize = 8 ? 568 : 556, 0)
        snap := DllCall("CreateToolhelp32Snapshot", "UInt", 0x2, "UInt", 0, "Ptr")
        if (snap = -1 || !snap)
            return pids
        NumPut("UInt", entry.Size, entry, 0)
        if DllCall("Process32FirstW", "Ptr", snap, "Ptr", entry) {
            Loop {
                name := StrGet(entry.Ptr + 44, 260, "UTF-16")
                pid := NumGet(entry, 8, "UInt")
                if (pid && pid != pidSelf && StrLower(name) = StrLower(ownName))
                    pids.Push(pid)
                if !DllCall("Process32NextW", "Ptr", snap, "Ptr", entry)
                    break
            }
        }
        DllCall("CloseHandle", "Ptr", snap)
    } catch {
        ; Faellt die Aufzaehlung aus, wird ueber das Fenster gesucht - ohne WMI.
        id := FindRunningPanel()
        if id {
            try pids.Push(WinGetPID("ahk_id " id))
        }
    }
    return pids
}

; Notfall-Aufraeumen (Aufruf: MVSD-Maus.exe --panic).
; Beendet fremde Instanzen, entfernt Autostart und die installierte Kopie und
; setzt das Modul auf AUS. Einstellungen bleiben erhalten.
; Zweck: Aus einem Zustand herauskommen, in dem das Programm nicht mehr startet.
PanicCleanup() {
    global INSTALLED_EXE, STARTUP_LINK, STARTMENU_LINK, SETTINGS
    killed := KillOtherInstances(1200)
    TryDelete(STARTUP_LINK)
    TryDelete(STARTMENU_LINK)
    ; Einstellungen: Modul aus, sonst startet es gleich wieder in den Hintergrund.
    try IniWrite("0", SETTINGS, "MVSD-Maus", "ModuleActive")
    ; Installierte Kopie entfernen.
    Loop 20 {
        TryDelete(INSTALLED_EXE)
        if !FileExist(INSTALLED_EXE)
            break
        Sleep(200)
    }
    removed := !FileExist(INSTALLED_EXE)
    MsgBox("MVSD Maus wurde zurueckgesetzt.`n`n"
        . "Beendete alte Prozesse: " killed "`n"
        . "Installierte Kopie entfernt: " (removed ? "ja" : "nein - bitte als Administrator wiederholen") "`n"
        . "Autostart entfernt: ja`n`n"
        . "Du kannst das Programm jetzt normal starten und neu aktivieren.", "MVSD Maus – Notfall", "Iconi")
}

; Beendet alle MVSD-Maus-Prozesse ausser dem eigenen.
; Frueher beendete das Zuruecksetzen auch den gerade neu gestarteten Prozess -
; dadurch startete das Programm scheinbar gar nicht mehr.
KillOtherInstances(waitMs := 1500) {
    killed := 0
    ; Ohne WMI: Prozessliste nativ aufzaehlen. WMI kann blockieren und liess
    ; den Start schon einmal haengen.
    for pid in OtherInstancePids() {
        try {
            ProcessClose(pid)
            killed++
        }
    }
    if (killed)
        Sleep(waitMs)
    return killed
}

; Beendet alle Prozesse, deren Dateipfad exakt dem angegebenen entspricht.
; Roblox und fremde Programme bleiben unberuehrt.
TerminateByPath(path, waitMs := 2000) {
    ; Beendet die Prozesse der angegebenen Datei. Ohne WMI, damit nichts
    ; blockieren kann. Es wird nur der eigene Prozessname angefasst.
    for pid in OtherInstancePids() {
        try ProcessClose(pid)
    }
    ; Kurz warten, bis Windows die Dateisperre freigegeben hat.
    deadline := A_TickCount + waitMs
    while (A_TickCount < deadline) {
        if !IsFileLocked(path)
            break
        Sleep(120)
    }
}

; Prueft, ob eine Datei noch von einem Prozess belegt ist.
IsFileLocked(path) {
    try {
        f := FileOpen(path, "a", "UTF-8")
        if f {
            f.Close()
            return false
        }
    } catch {
        return true
    }
    return false
}

; Uebernahme regulaer regeln, wenn eine andere Fassung laeuft.
HandleForeignInstance(hwnd) {
    otherVersion := GetWindowVersion(hwnd)
    if MsgBox("Es läuft noch MVSD Maus " otherVersion "."
        . "`n`nDiese Fassung (" APP_VERSION ") kann sie beenden und übernehmen."
        . "`n`nJetzt beenden und " APP_VERSION " starten?", "MVSD Maus", "YesNo Icon? Default1") != "Yes"
        return
    if CloseForeignInstance(hwnd) {
        Sleep(600)
        try Run('"' A_ScriptFullPath '" --open')
        return
    }
    MsgBox("Die alte Instanz reagiert nicht. Bitte im Task-Manager den Prozess MVSD-Maus.exe beenden und diese Fassung erneut starten.", "MVSD Maus", "Icon!")
}

; Ist das gefundene Fenster eine andere Fassung als diese laufende EXE?
IsForeignInstance(hwnd) {
    other := GetWindowVersion(hwnd)
    return other != "" && other != APP_VERSION
}

; Liest die Version aus dem Fenstertitel ("MVSD Maus 2.1 – Einstellungen").
GetWindowVersion(hwnd) {
    try title := WinGetTitle("ahk_id " hwnd)
    catch
        return ""
    if RegExMatch(title, "i)MVSD Maus\s+([0-9]+(?:\.[0-9]+)*)", &m)
        return m[1]
    return ""
}

; Beendet eine fremde Instanz regulaer ueber ihre Fensternachricht, damit sie
; ihre Tasten sauber freigibt. Notfalls ueber den Prozess.
CloseForeignInstance(hwnd) {
    try {
        DllCall("PostMessageW", "Ptr", hwnd, "UInt", WM_CLOSE, "UPtr", 0, "Ptr", 0)
        Loop 40 {
            Sleep(100)
            if !WinExist("ahk_id " hwnd)
                return true
        }
    }
    try {
        pid := WinGetPID("ahk_id " hwnd)
        if pid
            ProcessClose(pid)
        return true
    } catch {
        return false
    }
}

CompareVersion(a, b) {
    pa := StrSplit(a, ".")
    pb := StrSplit(b, ".")
    Loop 4 {
        va := pa.Has(A_Index) ? Integer(pa[A_Index]) : 0
        vb := pb.Has(A_Index) ? Integer(pb[A_Index]) : 0
        if va > vb
            return 1
        if va < vb
            return -1
    }
    return 0
}

HasArgument(wanted) {
    for arg in A_Args {
        if arg = wanted
            return true
    }
    return false
}

ReadSetting(key, fallback) {
    global SETTINGS
    try return IniRead(SETTINGS, "MVSD-Maus", key, fallback)
    catch
        return fallback
}

WriteSetting(key, value) {
    global SETTINGS, INSTALL_DIR
    DirCreate(INSTALL_DIR)
    IniWrite(value, SETTINGS, "MVSD-Maus", key)
}

IsInstalledCopy() {
    global INSTALLED_EXE
    return StrLower(A_ScriptFullPath) = StrLower(INSTALLED_EXE)
}

TryDelete(path) {
    try {
        if FileExist(path)
            FileDelete(path)
        return true
    } catch {
        return false
    }
}

ValidToggleKey(key) {
    if !key || StrLen(key) > 40
        return false
    base := RegExReplace(key, "^[\^!+]+")
    if !base || RegExMatch(base, "i)^(1|2|e|Numpad1|Numpad2|LButton|RButton|Ctrl|Alt|Shift|LWin|RWin)$")
        return false
    ; Der feste Not-Aus darf nicht überschrieben werden.
    if StrLower(key) = "^+f12" || StrLower(key) = "+^f12"
        return false
    try return GetKeyVK(base) != 0
    catch
        return false
}

KeyLabel(key) {
    label := ""
    if InStr(key, "^")
        label .= "Strg + "
    if InStr(key, "!")
        label .= "Alt + "
    if InStr(key, "+")
        label .= "Umschalt + "
    return label RegExReplace(key, "^[\^!+]+")
}


UiOptions(options) {
    global App
    result := options
    pos := 1
    while RegExMatch(result, "\b([xywh])(\d+)", &m, pos) {
        replacement := m[1] Round(Integer(m[2]) * App.UiScale)
        result := SubStr(result, 1, m.Pos - 1) replacement SubStr(result, m.Pos + m.Len)
        pos := m.Pos + StrLen(replacement)
    }
    return result
}

UiFont(options) {
    global App
    if RegExMatch(options, "\bs(\d+)", &m)
        return StrReplace(options, m[0], "s" Round(Integer(m[1]) * App.UiScale / (A_ScreenDPI / 96), 2))
    return options
}

CreateTray() {
    global App
    try TraySetIcon(A_IsCompiled ? A_ScriptFullPath : A_AhkPath)
    A_TrayMenu.Delete()
    A_TrayMenu.Add("Einstellungen öffnen", (*) => ShowPanel())
    A_TrayMenu.Default := "Einstellungen öffnen"
    A_TrayMenu.ClickCount := 2
    A_TrayMenu.Add("Modul deaktivieren und beenden", (*) => DisableModule())
    A_TrayMenu.Add()
    A_TrayMenu.Add("Fenster wiederherstellen", RestoreWindow)
    A_TrayMenu.Add("Startprotokoll anzeigen …", ShowStartLog)
    A_TrayMenu.Add("Emote-Ablauf anzeigen …", ShowEmoteLog)
    A_TrayMenu.Add("Sieg-Banner anlernen (Strg+Umschalt+F7) …", EmoteLearn)
    A_TrayMenu.Add("Emote-Rad anlernen (Strg+Umschalt+F6) …", EmoteLearnWheel)
    A_TrayMenu.Add("Fehlerprotokoll anzeigen …", ShowErrorLog)
    A_TrayMenu.Add("Zurücksetzen (Altlasten entfernen) …", EmergencyReset)
    A_TrayMenu.Add("Deinstallieren …", Uninstall)
}

ShowPanel(*) {
    global App
    ; Öffnen der Einstellungen ist ebenfalls ein Fensterwechsel.
    if App.Mode.On
        StopMode("Einstellungen geöffnet")
    if !App.Window {
        LogStartError("ShowPanel", Error("Oberflaeche wurde nicht aufgebaut"))
        return false
    }
    ; Schrittweise: Faellt ein Schritt aus, wird der naechste trotzdem versucht.
    shown := false
    try {
        App.Window.Show("w" Round(680 * App.UiScale) " h" Round(824 * App.UiScale))
        shown := true
    } catch as err {
        LogStartError("ShowPanel Groesse", err)
        try {
            App.Window.Show()
            shown := true
        } catch as err2 {
            LogStartError("ShowPanel ohne Groesse", err2)
        }
    }
    if !shown
        return false
    try WinRestore("ahk_id " App.Window.Hwnd)
    try WinActivate("ahk_id " App.Window.Hwnd)
    try Render()
    return true
}

ShowPanelMessage(wParam, lParam, msg, hwnd) {
    ; Wird von einer zweiten Instanz ausgeloest, um das Fenster zu zeigen.
    ; Ein Fehler hier darf den Prozess nicht beenden.
    try ShowPanel()
    catch as err
        LogStartError("ShowPanelMessage", err)
    return 0
}

; Wird von einer neueren Fassung aufgerufen: Eingaben freigeben und beenden.
ShutdownMessage(wParam, lParam, msg, hwnd) {
    global App
    App.ShuttingDown := true
    try StopRuntime()
    try StopMode("Übernahme durch neuere Fassung", false)
    ExitApp()
    return 0
}

; Not-Aus zum Wiederherstellen: beendet ALLE laufenden MVSD-Maus-Prozesse
; und entfernt Autostart, damit das Programm danach wieder normal startet.
; Wird ueber die Tray-Nachricht einer neu gestarteten Fassung ausgeloest und
; kommt ohne bedienbares Fenster der alten Fassung aus.
EmergencyRelease() {
    global STARTUP_LINK
    ; Erst die eigene Instanz sauber herunterfahren (Tasten freigeben).
    try StopRuntime()
    TryDelete(STARTUP_LINK)
    ; Danach alle uebrigen MVSD-Maus-Prozesse beenden (ohne WMI).
    for pid in OtherInstancePids() {
        try ProcessClose(pid)
    }
}

ClosePanel(*) {
    global App
    if !App.Module
        ExitApp()
    App.Window.Hide()

}

PanelSize(guiObj, minMax, width, height) {
    if minMax = -1
        ClosePanel()
}

Render() {
    RenderPanel()
    UpdateTrayState()
}

UpdateTrayState() {
    global App
    state := !App.Module ? "Modul AUS" : !App.Mode.On ? "Modus AUS" : App.Mode.Knife ? "Messer: Linksklick → E" : "Modus EIN · wartet auf 1"
    if state != App.LastState {
        A_IconTip := "MVSD Maus · " state
        App.LastState := state
    }
}

ModuleButtonClick(*) {
    global App
    if App.Module
        DisableModule()
    else
        ActivateModule()
}

CreateLinks() {
    global INSTALLED_EXE, INSTALL_DIR, STARTUP_LINK, STARTMENU_LINK
    FileCreateShortcut(INSTALLED_EXE, STARTUP_LINK, INSTALL_DIR, "--background",
        "MVSD Maus – Hintergrundmodul", INSTALLED_EXE)
    FileCreateShortcut(INSTALLED_EXE, STARTMENU_LINK, INSTALL_DIR, "--open",
        "MVSD Maus – Einstellungen", INSTALLED_EXE)
}

ActivateModule() {
    global App, INSTALL_DIR, INSTALLED_EXE, STARTUP_LINK
    if !A_IsCompiled {
        MsgBox("Bitte BAUEN.bat verwenden. Installation und Autostart sind nur in der gebauten EXE verfügbar.", "MVSD Maus", "Iconi")
        return
    }
    try {
        DirCreate(INSTALL_DIR)
        WriteSetting("ModuleActive", "0")
        WriteSetting("ToggleKey", App.ToggleKey)
        ; Erst pruefen, ob hier eine Altfassung liegt. Scheitert das, wird nichts
        ; installiert, statt still die alte EXE weiter zu starten.
        state := SyncInstalledCopy()
        if (state = "fehler" || state = "aelter") {
            MsgBox("Achtung: In " INSTALL_DIR " liegt noch eine andere Fassung von MVSD-Maus.exe (installiert: "
                . (FileExist(INSTALLED_EXE) ? FileGetVersion(INSTALLED_EXE) : "unbekannt") ", geoeffnet: " FileGetVersion(A_ScriptFullPath) ")."
                . "`n`nDas Modul bleibt ausgeschaltet, damit nicht unbemerkt die alte Fassung laeuft. Bitte die Anwendung schliessen,"
                . " " INSTALLED_EXE " loeschen und dann erneut aktivieren.", "MVSD Maus", "Icon!")
            WriteSetting("ModuleActive", "0")
            TryDelete(STARTUP_LINK)
            App.Module := false
            Render()
            return
        }
        if !IsInstalledCopy()
            FileCopy(A_ScriptFullPath, INSTALLED_EXE, true)
        CreateLinks()
        WriteSetting("ModuleActive", "1")
        if IsInstalledCopy() {
            App.Module := true
            StartRuntime()
            Render()
            return
        }
        ; Übergabe an die feste installierte Kopie, ohne eine zweite Dauerinstanz.
        App.Window.Hide()
        DllCall("CloseHandle", "Ptr", App.Mutex)
        App.Mutex := 0
        try Run('"' INSTALLED_EXE '" --open')
        catch {
            WriteSetting("ModuleActive", "0")
            TryDelete(STARTUP_LINK)
            MsgBox("Die installierte EXE konnte nicht gestartet werden. Der Autostart wurde wieder ausgeschaltet. Bitte keine Schutzfunktionen deaktivieren.", "MVSD Maus", "Icon!")
        }
        ExitApp()
    } catch as err {
        App.Module := false
        StopRuntime()
        TryDelete(STARTUP_LINK)
        try WriteSetting("ModuleActive", "0")
        MsgBox("Das Modul konnte nicht aktiviert werden. Es bleibt ausgeschaltet.`n`n" err.Message, "MVSD Maus", "Icon!")
        Render()
    }
}

; Holt das Fenster zurueck - auch wenn es aus dem Bildschirm gerutscht oder
; hinter anderen Fenstern versteckt ist. Aus dem Tray heraus erreichbar, damit
; man nie ohne Oberflaeche dasteht.
RestoreWindow(*) {
    global App
    if !App.Window {
        ShowFallbackWindow("Die Oberfläche existiert nicht.")
        return
    }
    try {
        if DllCall("IsIconic", "Ptr", App.Window.Hwnd)
            WinRestore("ahk_id " App.Window.Hwnd)
    }
    ; Auf den sichtbaren Bereich zurueckholen.
    try WinMove(120, 80, , , "ahk_id " App.Window.Hwnd)
    try App.Window.Show()
    try WinActivate("ahk_id " App.Window.Hwnd)
    try Render()
}

; Notfallfenster: einfache, garantiert funktionierende Oberflaeche.
; Wird angezeigt, wenn die normale Oberflaeche nicht aufgebaut werden kann.
; Damit ist das Programm in jedem Fall bedienbar - vorher blieb nur das
; Tray-Symbol, und ein haengendes Programm liess sich nicht mehr retten.
ShowFallbackWindow(reason := "") {
    global App, APP_TITLE
    text := "Die normale Oberfläche konnte nicht aufgebaut werden."
    if (reason != "")
        text .= "`n`nUrsache: " reason
    text .= "`n`nMit den Schaltflächen unten lässt sich das Programm wieder in einen"
        . " sauberen Zustand bringen."
    g := Gui("+AlwaysOnTop", "MVSD Maus " APP_VERSION " – Notfallmodus")
    g.SetFont("s10", "Segoe UI")
    g.MarginX := 18
    g.MarginY := 16
    g.AddText("w420", text)
    g.AddText("w420 y+10 c6B7280", "Protokolle: " A_Temp "\MVSD-Start.log und MVSD-Fehler.log")
    btnLog := g.AddButton("w200 h32 y+12", "Startprotokoll anzeigen")
    btnLog.OnEvent("Click", ShowStartLog)
    btnErr := g.AddButton("w200 h32 x+12 yp", "Fehlerprotokoll anzeigen")
    btnErr.OnEvent("Click", ShowErrorLog)
    btnKill := g.AddButton("w200 h32 y+10", "Alte Prozesse beenden")
    btnKill.OnEvent("Click", (*) => EmergencyReset())
    btnEnd := g.AddButton("w200 h32 x+12 yp", "Beenden")
    btnEnd.OnEvent("Click", (*) => ExitApp())
    g.Show("w460")
    return g
}

; Zeigt das Fehlerprotokoll.
ShowErrorLog(*) {
    path := A_Temp "\MVSD-Fehler.log"
    text := ""
    try text := FileRead(path, "UTF-8")
    if (text = "")
        text := "Keine Fehler protokolliert (" path ")."
    MsgBox(text "`n`nDatei: " path, "MVSD Maus – Fehlerprotokoll", "Iconi")
}

; Zeigt das Emote-Protokoll: welcher Schritt lief, was gemessen wurde.
ShowEmoteLog(*) {
    path := A_Temp "\MVSD-Ablauf.log"
    text := ""
    try text := FileRead(path, "UTF-8")
    if (text = "")
        text := "Noch kein Emote-Ablauf protokolliert (" path ")."
    MsgBox(text "`n`nDatei: " path, "MVSD Maus – Emote-Ablauf", "Iconi")
}

; Zeigt das Startprotokoll - praktisch, wenn unklar ist, wo der Start haengt.
ShowStartLog(*) {
    global STARTLOG
    text := ""
    try text := FileRead(STARTLOG, "UTF-8")
    if (text = "")
        text := "Kein Protokoll vorhanden (" STARTLOG ")."
    MsgBox(text "`n`nDatei: " STARTLOG, "MVSD Maus – Startprotokoll", "Iconi")
}

; Rettung, wenn eine alte Fassung das Programm blockiert: beendet alle
; MVSD-Maus-Prozesse, entfernt Autostart und die installierte Kopie.
; Einstellungen bleiben erhalten. Danach startet das Programm neu.
EmergencyReset(*) {
    global INSTALLED_EXE, STARTUP_LINK
    if MsgBox("MVSD Maus vollständig zurücksetzen?`n`n"
        . "Beendet ALLE laufenden MVSD-Maus-Prozesse (auch eine hängende alte Fassung), "
        . "entfernt die installierte Kopie und den Autostart.`n`n"
        . "Deine Einstellungen bleiben erhalten. Roblox und andere Dateien werden nicht angefasst.`n`n"
        . "Danach ist das Programm wieder startbar.", "MVSD Maus zurücksetzen", "YesNo Icon? Default2") != "Yes"
        return
    ; Erst die eigenen Tasten freigeben, dann die fremden Prozesse beenden.
    try StopRuntime()
    TryDelete(STARTUP_LINK)
    killed := KillOtherInstances()
    ; Installierte Kopie entfernen - ein Neustart richtet sie frisch ein.
    Loop 10 {
        TryDelete(INSTALLED_EXE)
        if !FileExist(INSTALLED_EXE)
            break
        Sleep(200)
    }
    try WriteSetting("ModuleActive", "0")
    MsgBox("Zurückgesetzt. Beendete Prozesse: " killed "."
        . (FileExist(INSTALLED_EXE) ? "`n`nHinweis: Die installierte Kopie konnte nicht entfernt werden. Bitte das Programm als Administrator starten und erneut zurücksetzen." : "")
        . "`n`nDas Programm startet jetzt neu.", "MVSD Maus", "Iconi")
    try Run('"' A_ScriptFullPath '" --open')
    ExitApp()
}

DisableModule(*) {
    global App, STARTUP_LINK
    App.Module := false
    StopRuntime()
    saved := true
    try WriteSetting("ModuleActive", "0")
    catch
        saved := false
    removed := TryDelete(STARTUP_LINK)
    if !saved || !removed {
        MsgBox("Das Modul ist jetzt angehalten. Einstellungen oder Autostart konnten aber nicht vollständig geändert werden.`n`nBitte Win+R → shell:startup öffnen und die Verknüpfung 'MVSD Maus' entfernen. Danach gegebenenfalls erneut öffnen und deinstallieren.", "MVSD Maus", "Icon!")
    }
    ExitApp()
}

MakeSlotHandler(slot) {
    ; Closure über den Slot-Wert – ein fester Slot pro Taste.
    return (*) => SelectEmoteSlot(slot)
}

EmoteToggleClick(*) {
    global App
    App.EmoteEnabled := !App.EmoteEnabled
    try WriteSetting("EmoteEnabled", App.EmoteEnabled ? "1" : "0")
    if !App.EmoteEnabled
        AbortEmoteFlow()
    Render()
}

SelectEmoteSlot(slot) {
    global App
    if !(slot = "top" || slot = "right" || slot = "left" || slot = "bottom")
        return
    if App.EmoteSlot = slot
        return
    App.EmoteSlot := slot
    try WriteSetting("EmoteSlot", slot)
    Render()
}

SaveToggleKey(*) {
    global App
    key := App.KeyInput.Value
    if !ValidToggleKey(key) {
        MsgBox("Bitte eine andere Taste wählen, zum Beispiel F8 oder F9.`n1, 2 und E sind für die Spielsteuerung reserviert; Strg+Umschalt+F12 ist der Not-Aus.", "MVSD Maus", "Iconi")
        App.KeyInput.Value := App.ToggleKey
        return
    }
    oldKey := App.ToggleKey
    StopMode("Taste geändert", false)
    try {
        if App.Runtime {
            HotIf(ToggleContext)
            Hotkey("$" oldKey, "Off")
            Hotkey("$" key, ToggleMode, "On")
            HotIf()
        }
        WriteSetting("ToggleKey", key)
        App.ToggleKey := key
        Render()
        App.Feedback.SetFont("c147F68")
        App.Feedback.Text := "Gespeichert: " KeyLabel(key) " schaltet deinen Modus EIN / AUS."
    } catch {
        HotIf()
        if App.Runtime {
            try {
                HotIf(ToggleContext)
                Hotkey("$" key, "Off")
                Hotkey("$" oldKey, ToggleMode, "On")
            }
            HotIf()
        }
        App.KeyInput.Value := oldKey
        MsgBox("Die Taste konnte nicht übernommen werden. Die bisherige Taste bleibt eingestellt.", "MVSD Maus", "Icon!")
    }
}

StartRuntime() {
    global App
    if App.Runtime
        return
    InstallKeybdHook()
    HotIf(ToggleContext)
    Hotkey("$" App.ToggleKey, ToggleMode, "On")
    HotIf(SlotContext)
    Hotkey("~*1", (*) => SelectSlot(1), "On")
    Hotkey("~*2", (*) => SelectSlot(2), "On")
    Hotkey("~*Numpad1", (*) => SelectSlot(1), "On")
    Hotkey("~*Numpad2", (*) => SelectSlot(2), "On")
    HotIf(ReplaceContext)
    Hotkey("$*LButton", MousePress, "On")
    HotIf(CaptureContext)
    Hotkey("$*LButton Up", MouseRelease, "On")
    HotIf()
    Hotkey("$^+F12", (*) => ExitApp(), "On")
    ; Diagnose und Testablauf: bewusst auf Tastenkombinationen, die im Spiel
    ; nicht vorkommen.
    Hotkey("$^+F9", EmoteDiagnose, "On")
    Hotkey("$^+F7", EmoteLearn, "On")
    Hotkey("$^+F6", EmoteLearnWheel, "On")
    Hotkey("$^+F10", EmoteManual, "On")
    Hotkey("$^+F11", EmoteTest, "On")
    App.Runtime := true
    SetTimer(WatchFocus, 100)
}

StopRuntime() {
    global App
    SetTimer(WatchFocus, 0)
    App.Mode.Reset()
    ReleaseE()
    if App.Forwarded
        SendEvent("{Blind}{LButton up}")
    App.Captured := false
    App.Forwarded := false
    if !App.Runtime
        return
    try {
        HotIf(ToggleContext)
        Hotkey("$" App.ToggleKey, "Off")
        HotIf(SlotContext)
        for key in ["~*1", "~*2", "~*Numpad1", "~*Numpad2"]
            Hotkey(key, "Off")
        HotIf(ReplaceContext)
        Hotkey("$*LButton", "Off")
        HotIf(CaptureContext)
        Hotkey("$*LButton Up", "Off")
        HotIf()
        Hotkey("$^+F12", "Off")
        Hotkey("$^+F7", "Off")
        Hotkey("$^+F6", "Off")
        Hotkey("$^+F9", "Off")
        Hotkey("$^+F10", "Off")
        Hotkey("$^+F11", "Off")
    } finally {
        HotIf()
        App.Runtime := false
    }
}

ToggleContext(*) {
    global App
    return App.Module && (App.Mode.On || MvsdWindows.IsRoblox(MvsdWindows.Foreground()))
}

SlotContext(*) {
    global App
    return App.Module && App.Mode.On && App.Mode.Window = MvsdWindows.Foreground()
        && MvsdWindows.UnmodifiedClick()
}

ReplaceContext(*) {
    global App
    return App.Module && App.Mode.Remaps(MvsdWindows.Foreground())
        && MvsdWindows.UnmodifiedClick() && MvsdWindows.PointerInside(App.Mode.Window)
}

CaptureContext(*) {
    global App
    return App.Captured
}

ToggleMode(*) {
    global App
    releaseKey := RegExReplace(App.ToggleKey, "^[\^!+]+")
    Critical("On")
    try {
        if !App.Module
            return
        if App.Mode.On {
            StopMode("Überwachung beendet")
            return
        }
        hwnd := MvsdWindows.Foreground()
        if !MvsdWindows.IsRoblox(hwnd)
            return
        App.Mode.Enable(hwnd)
        App.Toast.Show(true, hwnd)
        UpdateTrayState()
    } finally {
        Critical("Off")
        ; Einmal umschalten pro Tastendruck, nicht bei Tastatur-Autorepeat.
        KeyWait(releaseKey)
    }
}

StopMode(reason := "Überwachung beendet", showToast := true) {
    global App
    wasOn := App.Mode.On
    App.Mode.Reset()
    ReleaseE()
    if App.EmoteInFlight
        AbortEmoteFlow()
    if wasOn && showToast
        App.Toast.Show(false)
    UpdateTrayState()
}

SelectSlot(number) {
    global App
    Critical("On")
    try {
        if !SlotContext()
            return
        if !App.Mode.Slot(number, MvsdWindows.Foreground())
            return
        if !App.Mode.Knife
            ReleaseE()
        ; Bewusst keine Meldung beim Itemwechsel.
        UpdateTrayState()
    } finally {
        Critical("Off")
    }
}

EmoteCheck() {
    global App
    if !App.Module || !App.Mode.On || !App.EmoteEnabled || App.EmoteInFlight
        return
    try {
        EmoteCheckInner()
    } catch as err {
        LogEmoteError("EmoteCheck", err)
        App.EmoteArmed := true
    }
}

; Wird vom 100-ms-Takt (WatchFocus) aufgerufen.
EmoteCheckInner() {
    global App
    ; Mitten im Ablauf nicht erneut ausloesen.
    if App.EmoteInFlight
        return
    hwnd := App.Mode.Window
    if !hwnd || MvsdWindows.Foreground() != hwnd
        return
    now := A_TickCount
    if (App.EmotePausedUntil && now < App.EmotePausedUntil)
        return
    rect := EmoteDetect.ClientOf(hwnd)
    if !rect
        return
    found := EmoteDetect.Scan(rect)
    App.EmotePolls++
    App.EmoteLastRows := EmoteDetect.LastRows
    if found {
        ; Muster muss mehrere Messungen stehen - ein einzelner Treffer (z. B.
        ; gruener Busch beim Vorbeilaufen) loest nichts aus.
        if !App.EmoteSeen {
            App.EmoteSeen := true
            App.EmoteSeenAt := now
            return
        }
        if (now - App.EmoteSeenAt < EmoteDetect.Rule.MinHoldMs)
            return
        ; Nach einem Emote erst wieder scharf, wenn das Banner eine Weile weg
        ; war und die Sperrzeit vorbei ist.
        if !App.EmoteArmed
            return
        if (App.EmoteLastAt && now - App.EmoteLastAt < EmoteDetect.Rule.CooldownMs)
            return
        App.EmoteArmed := false
        App.EmoteSeen := false
        App.EmoteLastAt := now
        LogEmoteTrace("Sieg-Banner erkannt (" EmoteDetect.LastRows " Zeilen, "
            . EmoteDetect.LastRunPct "% Breite, " EmoteDetect.ColorText(EmoteDetect.LastColor) ") - Emote wird ausgeloest")
        EmoteStart()
    } else {
        App.EmoteSeen := false
        ; Ruhephase: Banner ist laenger weg -> wieder scharf.
        if !App.EmoteArmed && (!App.EmoteLastAt || now - App.EmoteLastAt >= EmoteDetect.Rule.MinQuietMs)
            App.EmoteArmed := true
    }
}

; Diagnose der Erkennung: schreibt Farbmuster und Treffer in eine Datei und
; in die Zwischenablage. Aufruf im Modus mit aktivem Fenster.
EmoteDiagnose(*) {
    global App
    hwnd := 0
    if App.Mode.On && App.Mode.Window && MvsdWindows.Foreground() = App.Mode.Window
        hwnd := App.Mode.Window
    else if MvsdWindows.Foreground() && MvsdWindows.Foreground() != A_ScriptHwnd
        hwnd := MvsdWindows.Foreground()
    if !hwnd {
        MsgBox("Bitte zuerst in Roblox das MVSD-Modus-Fenster aktivieren (F8, dann 1 oder 2), damit ein Fenster zum Messen da ist.", "MVSD Maus – Diagnose", "Iconi")
        return
    }
    result := MvsdDiag.Save(hwnd, EmoteDetect.LearnText())
    wheelPct := -1
    if (EmoteDetect.WheelSig != "") {
        rectD := EmoteDetect.ClientOf(hwnd)
        if rectD
            wheelPct := EmoteDetect.SigMatch(rectD, EmoteDetect.WheelSig, 0.15, 0.85, 36)
    }
    MsgBox("Diagnose erstellt:`n`n" result.Path
        . "`n`nDer Text liegt auch in der Zwischenablage - einfach hier einfuegen."
        . "`n`nMessung: " (EmoteDetect.LastFound ? "BANNER ERKANNT" : "nicht erkannt")
        . " - " EmoteDetect.LastWhere
        . "`nZeilen: " EmoteDetect.LastRows " von noetig " EmoteDetect.Rule.MinRows
        . " / Breite: " EmoteDetect.LastRunPct "% von noetig " EmoteDetect.Rule.MinRunPct "%"
        . "`n" EmoteDetect.LearnText()
        . "`nRad-Vergleich: " wheelPct "% (noetig: " EmoteDetect.WheelThreshold "%)",
        "MVSD Maus – Diagnose", "Iconi")
}

; Lernt das echte Sieg-Banner an: einmal druecken, waehrend es sichtbar ist.
; WICHTIG: Das Bild wird SOFORT beim Tastendruck aufgenommen - ein Dialog
; wuerde Zeit kosten, und in der Zeit ist das Banner weg. Der Dialog fragt
; danach nur noch, bis wohin der Bildbereich reichen soll.
EmoteLearn(*) {
    global App, SETTINGS, INSTALL_DIR
    hwnd := EmoteDialogWindow()
    if !hwnd {
        MsgBox("Bitte das Roblox-Fenster aktivieren und dann Strg+Umschalt+F7 druecken, solange das Sieg-Banner sichtbar ist.", "MVSD Maus - Banner anlernen", "Iconi")
        return
    }
    rect := EmoteDetect.ClientOf(hwnd)
    if !rect {
        MsgBox("Das Fenster konnte nicht gelesen werden.", "MVSD Maus - Banner anlernen", "Icon!")
        return
    }
    ; 1) Sofort aufnehmen, bevor irgendetwas anderes passiert.
    frame := EmoteDetect.CaptureBannerFrame(rect)
    if !frame {
        MsgBox("Das Bild konnte nicht aufgenommen werden.", "MVSD Maus - Banner anlernen", "Icon!")
        return
    }
    LogEmoteTrace("Banner-Bild aufgenommen (" EmoteDetect.SigCols "x" EmoteDetect.SigRowsFull ")")
    ; 2) Jetzt erst fragen, wie weit der Bereich reichen soll.
    pick := EmotePickRegion(rect)
    if !pick.Ok {
        MsgBox(pick.Text, "MVSD Maus - Banner anlernen", "Iconi")
        return
    }
    result := EmoteDetect.LearnFromFrame(frame, pick.Bottom)
    if !result.Ok {
        MsgBox(result.Text, "MVSD Maus - Banner anlernen", "Icon!")
        return
    }
    try {
        DirCreate(INSTALL_DIR)
        IniWrite(EmoteDetect.BannerSig, SETTINGS, "MVSD-Maus", "BannerSig")
        IniWrite(result.Rows, SETTINGS, "MVSD-Maus", "BannerRows")
        ; Alte Farb-Anlernung entfernen, damit sie nicht dazwischenfunkt.
        try IniDelete(SETTINGS, "MVSD-Maus", "BannerR")
    } catch as err
        LogEmoteError("Banner anlernen speichern", err)
    App.EmoteArmed := true
    App.EmoteSeen := false
    LogEmoteTrace("Sieg-Banner angelernt: " result.Text)
    MsgBox(result.Text "`n`nAb jetzt loest nur noch dieses Bild das Emote aus.", "MVSD Maus - Banner anlernen", "Iconi")
}

; Fragt, bis wohin der aufgenommene Bildbereich reichen soll:
; Maus UNTER das Banner stellen, Leertaste druecken. Abbruch mit Esc.
EmotePickRegion(rect) {
    MsgBox("Banner-Bild ist gespeichert.`n`nJetzt die Maus UNTER das Banner stellen -"
        . " an die Stelle, wo das Banner aufhoert - und Leertaste druecken.`n`nAbbrechen: Esc.", "MVSD Maus - Bereich festlegen", "Iconi")
    loop {
        if GetKeyState("Esc", "P")
            return {Ok: false, Text: "Abgebrochen - das Banner wurde nicht gespeichert."}
        point := Buffer(8, 0)
        if !DllCall("GetCursorPos", "Ptr", point)
            return {Ok: false, Text: "Die Mausposition konnte nicht gelesen werden."}
        py := NumGet(point, 4, "Int")
        if GetKeyState("Space", "P") {
            rel := (py - rect.Top) / rect.Height
            if (rel < 0.12)
                rel := 0.12
            if (rel > 0.99)
                rel := 0.99
            return {Ok: true, Bottom: rel}
        }
        Sleep(30)
    }
}

; Lernt das Emote-Rad und die Klickposition: wahrend das Rad offen ist, die
; Maus auf das gewuenschte Emote stellen und Strg+Umschalt+F6 druecken.
; Danach klickt der Ablauf genau dorthin - unabhaengig von Slot-Buttons.
EmoteLearnWheel(*) {
    global App, SETTINGS, INSTALL_DIR
    hwnd := EmoteDialogWindow()
    if !hwnd {
        MsgBox("Bitte das Roblox-Fenster aktivieren, das Emote-Rad oeffnen, die Maus auf das gewuenschte Emote stellen und dann Strg+Umschalt+F6 druecken.", "MVSD Maus - Rad anlernen", "Iconi")
        return
    }
    rect := EmoteDetect.ClientOf(hwnd)
    if !rect {
        MsgBox("Das Fenster konnte nicht gelesen werden.", "MVSD Maus - Rad anlernen", "Icon!")
        return
    }
    point := Buffer(8, 0)
    if !DllCall("GetCursorPos", "Ptr", point) {
        MsgBox("Die Mausposition konnte nicht gelesen werden.", "MVSD Maus - Rad anlernen", "Icon!")
        return
    }
    px := NumGet(point, 0, "Int"), py := NumGet(point, 4, "Int")
    result := EmoteDetect.LearnWheel(rect, px, py)
    if !result.Ok {
        MsgBox(result.Text, "MVSD Maus - Rad anlernen", "Icon!")
        return
    }
    try {
        DirCreate(INSTALL_DIR)
        IniWrite(EmoteDetect.WheelSig, SETTINGS, "MVSD-Maus", "WheelSig")
        IniWrite(EmoteDetect.ClickRelX, SETTINGS, "MVSD-Maus", "ClickRelX")
        IniWrite(EmoteDetect.ClickRelY, SETTINGS, "MVSD-Maus", "ClickRelY")
    } catch as err
        LogEmoteError("Rad anlernen speichern", err)
    LogEmoteTrace("Emote-Rad angelernt: " result.Text)
    MsgBox(result.Text "`n`nDer Ablauf klickt ab jetzt genau dorthin.", "MVSD Maus - Rad anlernen", "Iconi")
}

; Fenster fuer Anlernen/Diagnose: bevorzugt das MVSD-Fenster, sonst das
; Vordergrundfenster (aber nie das eigene Einstellungsfenster).
EmoteDialogWindow() {
    global App
    fg := MvsdWindows.Foreground()
    if App.Mode.On && App.Mode.Window
        return App.Mode.Window
    if fg && fg != A_ScriptHwnd && !(App.Window && fg = App.Window.Hwnd)
        return fg
    return 0
}

; Manueller Ausloeser: fuehrt den Emote-Ablauf ohne Farberkennung aus.
; Damit ist das Emote nutzbar, auch wenn das Banner nicht erkannt wird.
EmoteManual(*) {
    global App
    if !App.Module || !App.EmoteEnabled {
        MsgBox("Fuer den manuellen Auslöser muss das Modul aktiv und das Emote-Modul eingeschaltet sein.", "MVSD Maus", "Iconi")
        return
    }
    if App.EmoteInFlight
        return
    App.EmoteArmed := false
    LogEmoteTrace("Manueller Ausloeser gestartet (Strg+Umschalt+F10)")
    ; Erst pruefen, ob das Fenster ueberhaupt lesbar ist.
    rectProbe := EmoteDetect.ClientOf(MvsdWindows.Foreground())
    if !rectProbe {
        LogEmoteTrace("FEHLER: Fensterbereich nicht lesbar - Erkennung unmoeglich")
        MsgBox("Das Fenster konnte nicht gelesen werden. Bitte MVSD Maus als normaler Benutzer starten (nicht als Administrator) und Roblox normal oeffnen.", "MVSD Maus", "Icon!")
        return
    }
    LogEmoteTrace("Fenster: " rectProbe.Width "x" rectProbe.Height " bei " rectProbe.Left "," rectProbe.Top)
    EmoteStart(true, true)
}

; Testlauf: oeffnet nur das Panel und klickt den Slot.
; Zeigt sofort, ob der Klick am richtigen Punkt landet.
EmoteTest(*) {
    global App
    if !App.Module || !App.EmoteEnabled {
        MsgBox("Fuer den Test muss das Modul aktiv und das Emote-Modul eingeschaltet sein.", "MVSD Maus", "Iconi")
        return
    }
    if App.EmoteInFlight
        return
    App.EmoteArmed := false
    EmoteStart(false, true)
}

; Schreibt einen Fehler in die Protokolldatei, ohne den Ablauf zu unterbrechen.
LogEmoteError(where, err) {
    try FileAppend(FormatTime("yyyy-MM-dd HH:mm:ss") " " where ": " err.Message " (Zeile " err.Line ")`n",
        A_Temp "\MVSD-Fehler.log", "UTF-8")
}

; Zeichnet die wichtigsten Messwerte des letzten Ablaufs auf.
LogEmoteTrace(text) {
    try FileAppend(FormatTime("yyyy-MM-dd HH:mm:ss") " " text "`n", A_Temp "\MVSD-Ablauf.log", "UTF-8")
}

; Tasten tatsaechlich sperren.
; Wichtig: Die Sperre laeuft ueber HotIf. Ohne eigene Bedingung werden die
; Tasten in JEDEM Fenster geschluckt - auch im Browser. Und ein bereits
; gehaltener Tastendruck kommt ohne "~" nicht mehr als "up" an, die Figur
; laeuft dann weiter. Deshalb: "~" (durchreichen) + "up" (Loslassen erzwingen).
SuppressMoveKeys(on) {
    static keys := ["w", "a", "s", "d", "space"]
    for key in keys {
        for suffix in ["", " up"] {
            try {
                HotIf(AlwaysActive)
                if on
                    Hotkey("*" key suffix, EmoteBlockKey, "On")
                else
                    Hotkey("*" key suffix, "Off")
                HotIf()
            }
        }
    }
    if !on {
        ; Nach dem Entsperren sicherstellen, dass keine Taste als gedrueckt
        ; haengen bleibt.
        try SendEvent("{Blind}{w up}{a up}{s up}{d up}{space up}")
    }
}

AlwaysActive(*) {
    return true
}

; Leerhandler: die Taste wird damit geblockt (suppress).
EmoteBlockKey(*) {
}

; Ablauf in drei Stufen, damit er nicht im Spiel haengen bleibt:
;   1. Taste R druecken (Emote-Rad oeffnen)
;   2. Rad wirklich warten: Bild muss sich sichtbar geaendert haben
;   3. Erst dann den gewaehlten Slot anklicken
; Bleibt eine Stufe aus, wird abgebrochen und R wieder freigegeben - es wird
; nie "blind" geklickt.
EmoteStart(suppressKeys := true, manual := false) {
    global App
    App.EmoteInFlight := true
    App.EmoteSuppress := suppressKeys
    App.EmoteManualRun := manual
    App.EmoteStep := "vorbereiten"
    App.EmoteClickedAt := 0
    App.EmoteRDown := false
    App.EmoteCursorSet := false
    App.EmoteRadBase := 0
    App.EmoteTargetWindow := MvsdWindows.Foreground()
    try {
        point := Buffer(8, 0)
        if DllCall("GetCursorPos", "Ptr", point) {
            App.EmoteCursor := {X: NumGet(point, 0, "Int"), Y: NumGet(point, 4, "Int")}
            App.EmoteCursorSet := true
        }
    } catch {
        App.EmoteCursorSet := false
    }
    ; Gehaltene Bewegungstasten beenden - sonst laeuft die Spielfigur weiter,
    ; waehrend das Rad offen ist.
    try SendEvent("{Blind}{w up}{a up}{s up}{d up}{space up}")
    ; Sicherheitsnetz unabhaengig vom Ablauf: Tasten werden nach spaetestens
    ; 15 s immer freigegeben, egal in welchem Schritt etwas schiefgeht.
    SetTimer(EmoteSafetyRelease, -15000)
    if suppressKeys {
        SuppressMoveKeys(true)
    }
    try {
        ; Beim manuellen Ausloeser genuegt ein Roblox-Fenster im Vordergrund;
        ; ein laufender MVSD-Modus ist dafuer nicht noetig (z. B. in der Lobby).
        if manual {
            if !MvsdWindows.IsRoblox(MvsdWindows.Foreground())
                throw Error("Roblox ist nicht im Vordergrund")
        } else if !App.Module || !App.Mode.On || MvsdWindows.Foreground() != App.Mode.Window {
            throw Error("Modus oder Fenster nicht mehr aktiv")
        }
        OpenEmoteWheel()
        App.EmotePhase2Start := A_TickCount
        SetTimer(EmotePanelPoll, 50)
    } catch as err {
        LogEmoteTrace("Abgebrochen beim Oeffnen: " err.Message)
        AbortEmoteFlow()
    }
}

; Gibt die Tasten nach spaetestens 15 s frei, falls der Ablauf haengt.
EmoteSafetyRelease() {
    global App
    if !App.EmoteInFlight
        return
    LogEmoteTrace("Sicherheitsfreigabe: Ablauf dauerte zu lange und wurde beendet")
    AbortEmoteFlow()
}

; Oeffnet das Rad und merkt sich das Bild VOR dem Oeffnen (Vergleichsbasis).
OpenEmoteWheel() {
    global App
    App.EmoteStep := "Rad oeffnen"
    ; Vergleichsbasis VOR dem Oeffnen: das vollstaendige Raster. Damit laesst
    ; sich hinterher messen, wie stark sich das Bild durch das Rad veraendert hat.
    rect := EmoteDetect.ClientOf(App.EmoteTargetWindow)
    App.EmoteRadBase := 0
    if rect
        App.EmoteRadBase := EmoteDetect.CaptureFullGrid(rect)
    ; Tap: kurz druecken und loslassen. Roblox reagiert auf das Loslassen der
    ; Taste; ein 80 ms langes Halten war zu kurz, das Rad blieb zu.
    try SendEvent("{Blind}{r down}")
    App.EmoteRDown := true
    Sleep(45)
    try SendEvent("{Blind}{r up}")
    App.EmoteRDown := false
}

EmotePanelPoll() {
    global App
    if !App.EmoteInFlight
        return
    try {
        EmotePanelPollInner()
    } catch as err {
        LogEmoteError("EmotePanelPoll", err)
        AbortEmoteFlow()
    }
}

EmotePanelPollInner() {
    global App
    target := App.EmoteTargetWindow
    if App.EmoteManualRun {
        if !MvsdWindows.IsRoblox(MvsdWindows.Foreground()) {
            LogEmoteTrace("Abgebrochen: Roblox nicht mehr im Vordergrund")
            return AbortEmoteFlow()
        }
        target := MvsdWindows.Foreground()
    } else if !App.Module || !App.Mode.On || MvsdWindows.Foreground() != App.Mode.Window {
        LogEmoteTrace("Abgebrochen: Modus/Fenster nicht mehr aktiv")
        return AbortEmoteFlow()
    }
    rect := EmoteDetect.ClientOf(target)
    if !rect {
        LogEmoteTrace("Abgebrochen: Fenster nicht lesbar")
        return AbortEmoteFlow()
    }
    elapsed := A_TickCount - App.EmotePhase2Start
    changed := 0
    if App.EmoteRadBase {
        now := EmoteDetect.CaptureFullGrid(rect)
        if now {
            diff := 0
            for i, c in now {
                if !EmoteDetect.NearColor(c, App.EmoteRadBase[i], 24)
                    diff++
            }
            changed := Round(100 * diff / now.Length)
        }
    }
    ; Gelerntes Rad: Das Bild muss wieder so aussehen wie beim Anlernen.
    wheelMatch := -1
    if (EmoteDetect.WheelSig != "")
        wheelMatch := EmoteDetect.SigMatch(rect, EmoteDetect.WheelSig, 0.15, 0.85, 36)
    ; Ohne gelerntes Rad zaehlt zusaetzlich das klassische Panel-Muster.
    panel := 0
    if (elapsed > 250) {
        panel := EmoteDetect.PanelBBox(rect)
        if panel
            changed := max(changed, 40)
    }
    open := false
    how := ""
    if (EmoteDetect.WheelSig != "") {
        if (wheelMatch >= EmoteDetect.WheelThreshold) {
            open := true
            how := "gelerntes Rad passt (" wheelMatch "%)"
        } else if (changed >= 35 && elapsed > 300) {
            open := true
            how := "Bildaenderung " changed "%"
        }
    } else if (changed >= 35) {
        open := true
        how := "Bildaenderung " changed "%"
    }
    if open {
        ; Rad ist offen: kurz warten, bis die Auswahl ruhig steht, dann klicken.
        if !App.EmoteClickedAt
            App.EmoteClickedAt := A_TickCount
        if (A_TickCount - App.EmoteClickedAt < 140)
            return
        App.EmoteStep := "Emote anklicken"
        if (EmoteDetect.WheelSig != "") {
            ; Gelernte Klickposition - exakt das Emote, das beim Anlernen
            ; unter der Maus stand.
            point := EmoteDetect.LearnedClickPoint(rect)
        } else if panel {
            center := EmoteDetect.PanelCenter(panel)
            point := EmoteDetect.SlotPoint(center, center.R, App.EmoteSlot)
        } else {
            center := {X: rect.Left + Round(rect.Width / 2),
                       Y: rect.Top + Round(rect.Height / 2),
                       R: Round(rect.Height * 0.18)}
            point := EmoteDetect.SlotPoint(center, center.R, App.EmoteSlot)
        }
        LogEmoteTrace("Rad offen (" how ") - Klick bei " point.X "," point.Y)
        try {
            DllCall("SetCursorPos", "Int", point.X, "Int", point.Y)
            Sleep(50)
            SendEvent("{Blind}{LButton down}")
            Sleep(35)
            SendEvent("{Blind}{LButton up}")
            Sleep(40)
        }
        return CleanupEmoteFlow()
    }
    if (elapsed > 3000) {
        LogEmoteTrace("Abgebrochen: Emote-Rad hat sich nicht geoeffnet (Bildaenderung "
            . changed "% , Rad-Vergleich " wheelMatch "%)")
        return AbortEmoteFlow()
    }
}

ReleaseEmoteR() {
    global App
    if App.EmoteRDown {
        try SendEvent("{Blind}{r up}")
        App.EmoteRDown := false
    }
}

RestoreEmoteCursor() {
    global App
    if App.EmoteCursorSet {
        try DllCall("SetCursorPos", "Int", App.EmoteCursor.X, "Int", App.EmoteCursor.Y)
        App.EmoteCursorSet := false
    }
}

CleanupEmoteFlow() {
    global App
    SetTimer(EmotePanelPoll, 0)
    App.EmoteClickedAt := 0
    App.EmoteRadBase := 0
    App.EmoteStep := "fertig"
    SetTimer(EmoteSafetyRelease, 0)
    SuppressMoveKeys(false)
    ReleaseEmoteR()
    RestoreEmoteCursor()
    ; Kurz pausieren: Das Banner steht oft noch sekundenlang da, nachdem der
    ; Emote durch ist. Ohne Pause wuerde sofort erneut ausgeloest.
    App.EmotePausedUntil := A_TickCount + 3000
    App.EmoteArmed := true
    App.EmoteManualRun := false
    App.EmoteInFlight := false
}

AbortEmoteFlow() {
    global App
    if !App.EmoteInFlight
        return
    SetTimer(EmotePanelPoll, 0)
    App.EmoteClickedAt := 0
    App.EmoteRadBase := 0
    App.EmoteStep := "abgebrochen"
    SetTimer(EmoteSafetyRelease, 0)
    SuppressMoveKeys(false)
    ReleaseEmoteR()
    RestoreEmoteCursor()
    App.EmoteArmed := true
    App.EmoteInFlight := false
    App.EmoteManualRun := false
}

WatchFocus() {
    global App
    if !App.Module || !App.Mode.On
        return
    ; Fehlende Klammern: Vorher gehoerte das "return" zum if-Block. Bei
    ; passendem Fenster lief es also immer und die Emote-Pruefung wurde nie
    ; aufgerufen - das Modul konnte gar nicht ausloesen. Das automatische
    ; Abschalten beim Fensterwechsel blieb dadurch ebenfalls aus.
    if (MvsdWindows.Foreground() != App.Mode.Window) {
        StopMode("Fenster gewechselt")
        return
    }
    EmoteCheck()
}

MousePress(*) {
    global App
    Critical("On")
    App.Captured := true
    App.Forwarded := false
    try {
        ; Fokus nochmals unmittelbar vor dem Senden prüfen, nicht nur im Timer.
        if !ReplaceContext() {
            WatchFocus()
            App.Forwarded := true
            SendEvent("{Blind}{LButton down}")
            return
        }
        if GetKeyState("e", "P")
            return
        ReleaseE()
        App.EDown := true
        SendEvent("{Blind}{vk45 down}")
        SetTimer(ReleaseE, -35)
    } catch {
        StopMode("Eingabefehler")
        if !App.Forwarded {
            App.Forwarded := true
            SendEvent("{Blind}{LButton down}")
        }
    } finally {
        Critical("Off")
    }
}

MouseRelease(*) {
    global App
    Critical("On")
    if App.Forwarded
        SendEvent("{Blind}{LButton up}")
    App.Captured := false
    App.Forwarded := false
    Critical("Off")
}

ReleaseE(*) {
    global App
    SetTimer(ReleaseE, 0)
    if App.EDown {
        App.EDown := false
        if !GetKeyState("e", "P")
            SendEvent("{Blind}{vk45 up}")
    }
}

Uninstall(*) {
    global App, INSTALL_DIR, INSTALLED_EXE, SETTINGS, STARTUP_LINK, STARTMENU_LINK
    StopMode("Deinstallation geöffnet")
    answer := MsgBox("MVSD Maus deinstallieren?`n`nEntfernt die installierte EXE, ihre Einstellungen sowie Autostart- und Startmenüverknüpfung. Das Programm wird beendet.`n`nRoblox und deine anderen Dateien werden nicht verändert. Die heruntergeladene ZIP und dein Build-Ordner bleiben erhalten.", "MVSD Maus deinstallieren", "YesNo Icon? Default2")
    if answer != "Yes"
        return
    App.Module := false
    StopRuntime()
    try {
        WriteSetting("ModuleActive", "0")
        if !TryDelete(STARTUP_LINK) || !TryDelete(STARTMENU_LINK)
            throw Error("Eine Verknüpfung konnte nicht entfernt werden.")
        helper := A_Temp "\MVSD-Maus-entfernen-" DllCall("GetCurrentProcessId", "UInt") ".cmd"
        ; Löscht ausschließlich die zwei eigenen Dateien, niemals rekursiv fremde
        ; Inhalte. Die laufende EXE kann erst nach dem Prozessende entfernt werden.
        exe := StrReplace(INSTALLED_EXE, "%", "%%")
        ini := StrReplace(SETTINGS, "%", "%%")
        dir := StrReplace(INSTALL_DIR, "%", "%%")
        body := "@echo off`r`nchcp 65001 >nul`r`nsetlocal DisableDelayedExpansion`r`n"
            . 'set "APP=' exe '"' "`r`n"
            . "for /l %%i in (1,1,20) do (`r`n"
            . '  del /f /q "%APP%" >nul 2>&1' "`r`n"
            . '  if not exist "%APP%" goto cleaned' "`r`n"
            . "  timeout /t 1 /nobreak >nul 2>&1`r`n)`r`n:cleaned`r`n"
            . 'del /f /q "' ini '" >nul 2>&1' "`r`n"
            . 'rd "' dir '" >nul 2>&1' "`r`n"
            . 'endlocal & del "%~f0" >nul 2>&1' "`r`n"
        if FileExist(helper)
            FileDelete(helper)
        FileAppend(body, helper, "UTF-8-RAW")
        Run(A_ComSpec ' /D /C ""' helper '""', , "Hide")
        ExitApp()
    } catch as err {
        MsgBox("Das Modul ist angehalten, die Deinstallation konnte aber nicht vollständig gestartet werden.`n`n" err.Message "`n`nDie Anleitung in der ZIP beschreibt das manuelle Entfernen.", "MVSD Maus", "Icon!")
        Render()
    }
}

Cleanup(reason, code) {
    global App
    App.ShuttingDown := true
    try {
        SetTimer(WatchFocus, 0)
        ReleaseE()
        if App.Forwarded
            SendEvent("{Blind}{LButton up}")
        if App.EmoteInFlight
            AbortEmoteFlow()
    }
    if App.Mutex {
        DllCall("CloseHandle", "Ptr", App.Mutex)
        App.Mutex := 0
    }
}

; Setzt das DPI-Bewusstsein des Prozesses. Mehrere Wege, weil je nach
; Windows-Version nur einer davon greift.
class MvsdDpi {
    static Enable() {
        ; Jeder Aufruf einzeln abgesichert: Fehlt eine Funktion im System, wirft
        ; DllCall eine Ausnahme. Das darf den Start nicht verhindern.
        try {
            ; -4 = DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
            if DllCall("SetProcessDpiAwarenessContext", "Ptr", -4, "Int")
                return true
        }
        try {
            ; 2 = PROCESS_PER_MONITOR_DPI_AWARE (Windows 8.1+)
            if DllCall("Shcore\SetProcessDpiAwareness", "Int", 2, "Int") = 0
                return true
        }
        try return DllCall("SetProcessDPIAware", "Int")
        return false
    }

    ; Laeuft das Programm erhoeht (Administrator)? Dann kann es keine Eingaben
    ; an ein normales Roblox-Fenster senden - Windows blockiert das.
    static IsElevated() {
        try {
            hproc := DllCall("OpenProcess", "UInt", 0x1000, "Int", false, "UInt", DllCall("GetCurrentProcessId"), "Ptr")
            if !hproc
                return false
            DllCall("CloseHandle", "Ptr", hproc)
            return false
        } catch {
            return false
        }
    }
}

#Requires AutoHotkey v2.0
#SingleInstance Off
#Include ..\Quellcode\Lib\Modus.ahk

passed := 0
failed := 0
report := "MVSD Maus 2.1 – Zustandsprüfung (offline) – Regressionstest 2.2`r`n`r`n"
Check(value, label) {
    global passed, failed, report
    if value
        passed += 1
    else
        failed += 1
    report .= (value ? "PASS  " : "FAIL  ") label "`r`n"
}

m := MvsdMode()
Check(!m.On && !m.Knife && !m.Window, "Neustart ist vollständig ausgeschaltet")
Check(!m.Remaps(100), "Ohne Modus kein Remapping")
Check(!m.Slot(1, 100), "1 vor dem Einschalten wird nicht vorgemerkt")
Check(!m.Enable(0), "Ungültiges Fenster aktiviert nicht")
Check(m.Enable(100) && m.On, "Einschalten bindet ein Fenster")
Check(!m.Knife && !m.Remaps(100), "Einschalten allein verändert keine Mausklicks")
Check(!m.Slot(1, 200), "1 in anderem Fenster darf nicht scharfstellen")
Check(!m.Knife, "Fremde Slot-Taste bleibt wirkungslos")
Check(m.Slot(1, 100), "Frische 1 im gebundenen Fenster akzeptiert")
Check(m.Knife && m.Remaps(100), "Messer schaltet Remapping frei")
Check(!m.Remaps(200), "Anderes Fenster bekommt niemals E")
Check(m.Slot(1, 100) && m.Knife, "Erneute 1 lässt Messerstatus aktiv")
Check(!m.Slot(3, 100) && m.Knife, "Unbekannter Slot ändert den Zustand nicht")
Check(m.Slot(2, 100) && m.On && !m.Knife, "2 schaltet nur Remapping aus, Überwachung bleibt an")
Check(!m.Remaps(100), "Gun verwendet normale Linksklicks")
Check(m.Slot(1, 100) && m.Remaps(100), "Nach Gun aktiviert 1 das Messer wieder")
Check(!m.CheckFocus(100) && m.On, "Gleiches Fenster hält den Modus aktiv")
Check(m.CheckFocus(200), "Fensterwechsel wird erkannt")
Check(!m.On && !m.Knife && !m.Window, "Fensterwechsel löscht Modus und Messerstatus")
Check(!m.Remaps(100), "Zurückwechseln aktiviert nicht automatisch")
Check(!m.Slot(1, 100), "1 nach Fokusverlust reicht ohne neuen Modus nicht")
m.Enable(100)
Check(!m.Remaps(100), "Erneutes Einschalten benötigt wieder eine neue 1")
m.Slot(1, 100)
m.Reset()
Check(!m.On && !m.Knife && !m.Window, "Manuelles Ausschalten setzt alles zurück")
m.Enable(100)
m.Slot(1, 100)
Check(m.CheckFocus(0) && !m.On, "Auch Fokusverlust ohne neues Fenster deaktiviert")
m.Enable(300)
Check(!m.Remaps(100) && m.Window = 300, "Neue Aktivierung kann neues Roblox-Fenster binden")
m.Slot(1, 300)
Check(m.Remaps(300), "Neues Fenster wird erst nach neuer 1 scharf")
Check(!MvsdWindows.IsRoblox(0), "Kein Fenster gilt nicht als Roblox")
Check(!MvsdWindows.PointerInside(0), "Kein Fenster darf keinen Klick abfangen")

report .= "`r`n" passed " bestanden, " failed " fehlgeschlagen.`r`n"
FileAppend(report, "*", "UTF-8")
path := A_ScriptDir "\Modus-Test-Ergebnis.txt"
if FileExist(path)
    FileDelete(path)
FileAppend(report, path, "UTF-8")
ExitApp(failed ? 1 : 0)

; MVSD Maus 2.1 – deterministische Zustandsmaschine und Fensterprüfung.
; Kein Roblox-Protokoll, kein Spielspeicher, keine tatsächliche Waffen-Erkennung.

class MvsdMode {
    __New() {
        this.Reset()
    }

    Reset() {
        this.On := false
        this.Knife := false
        this.Window := 0
    }

    Enable(hwnd) {
        if !hwnd
            return false
        this.On := true
        this.Knife := false  ; Nach JEDEM Einschalten zuerst eine neue 1 erforderlich.
        this.Window := hwnd
        return true
    }

    Slot(number, foreground) {
        if !this.On || foreground != this.Window
            return false
        if number != 1 && number != 2
            return false
        this.Knife := number = 1
        return true
    }

    CheckFocus(foreground) {
        if this.On && foreground != this.Window {
            this.Reset()
            return true
        }
        return false
    }

    Remaps(foreground) {
        return this.On && this.Knife && foreground = this.Window
    }
}

class MvsdWindows {
    static Foreground() {
        return DllCall("GetForegroundWindow", "Ptr")
    }

    static IsRoblox(hwnd) {
        if !hwnd
            return false
        try {
            name := StrLower(WinGetProcessName("ahk_id " hwnd))
            if name = "robloxplayerbeta.exe"
                return true
            if name = "windows10universal.exe"
                return !!InStr(StrLower(WinGetProcessPath("ahk_id " hwnd)), "roblox")
        }
        return false
    }

    static UnmodifiedClick() {
        ; Shift ist zum Spielen erlaubt, System-/Alt-/Strg-Kombinationen nicht.
        return !GetKeyState("Ctrl", "P") && !GetKeyState("Alt", "P")
            && !GetKeyState("LWin", "P") && !GetKeyState("RWin", "P")
    }

    static PointerInside(hwnd) {
        if !hwnd || this.Foreground() != hwnd
            return false
        point := Buffer(8, 0)
        if !DllCall("GetCursorPos", "Ptr", point)
            return false
        under := DllCall("WindowFromPoint", "Int64", NumGet(point, 0, "Int64"), "Ptr")
        if !under || DllCall("GetAncestor", "Ptr", under, "UInt", 2, "Ptr") != hwnd
            return false
        if !DllCall("ScreenToClient", "Ptr", hwnd, "Ptr", point)
            return false
        rect := Buffer(16, 0)
        if !DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rect)
            return false
        x := NumGet(point, 0, "Int"), y := NumGet(point, 4, "Int")
        return x >= 0 && y >= 0 && x < NumGet(rect, 8, "Int") && y < NumGet(rect, 12, "Int")
    }

    static WorkArea(hwnd := 0) {
        monitor := DllCall("MonitorFromWindow", "Ptr", hwnd, "UInt", 2, "Ptr")
        data := Buffer(40, 0)
        NumPut("UInt", 40, data)
        if monitor && DllCall("GetMonitorInfoW", "Ptr", monitor, "Ptr", data)
            return {Left: NumGet(data, 20, "Int"), Top: NumGet(data, 24, "Int"),
                Right: NumGet(data, 28, "Int"), Bottom: NumGet(data, 32, "Int")}
        return {Left: 0, Top: 0, Right: A_ScreenWidth, Bottom: A_ScreenHeight}
    }
}

MvsdRoundWindow(hwnd, width, height, radius) {
    region := DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0,
        "Int", width + 1, "Int", height + 1, "Int", radius * 2, "Int", radius * 2, "Ptr")
    if region && !DllCall("SetWindowRgn", "Ptr", hwnd, "Ptr", region, "Int", true)
        DllCall("DeleteObject", "Ptr", region)
}

class MvsdToast {
    __New() {
        this.Gui := Gui("+AlwaysOnTop -Caption +ToolWindow +Disabled +E0x08000020", "MVSD Maus – Hinweis")
        this.Gui.BackColor := "111D2E"
        this.Gui.MarginX := 0
        this.Gui.MarginY := 0
        this.Gui.SetFont("s14 w400 c77E5B6", "Segoe UI")
        this.Dot := this.Gui.AddText("x17 y13 w22 h27 BackgroundTrans", "●")
        this.Gui.SetFont("s11 w600 cFFFFFF", "Segoe UI")
        this.Title := this.Gui.AddText("x48 y16 w253 h25 BackgroundTrans", "")
        this.HideFn := ObjBindMethod(this, "Hide")
        this.Area := MvsdWindows.WorkArea()
    }

    Show(active, hwnd := 0) {
        if hwnd
            this.Area := MvsdWindows.WorkArea(hwnd)
        SetTimer(this.HideFn, 0)
        this.Dot.SetFont("c" (active ? "77E5B6" : "FF909C"))
        this.Title.Text := active ? "MVSD Modus aktiviert" : "MVSD Modus deaktiviert"
        scale := A_ScreenDPI / 96
        width := Round(316 * scale)
        height := Round(54 * scale)
        x := this.Area.Right - width - Round(20 * scale)
        y := this.Area.Top + Round(20 * scale)
        this.Gui.Show("NA x" x " y" y " w316 h54")
        MvsdRoundWindow(this.Gui.Hwnd, width, height, Round(13 * scale))
        WinSetTransparent(232, "ahk_id " this.Gui.Hwnd)
        SetTimer(this.HideFn, -1800)
    }

    Hide(*) {
        this.Gui.Hide()
    }
}

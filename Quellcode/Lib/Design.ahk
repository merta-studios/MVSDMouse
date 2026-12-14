; MVSD Maus 2.1 – überarbeitete Oberfläche.
; Native Windows-Steuerelemente, eigens gezeichnete Buttons; keine Webansicht,
; keine externen Assets, keine Netzwerkverbindung, keine Änderung der Spiel-Hooks.

CreatePanel() {
    global App, APP_TITLE
    work := MvsdWindows.WorkArea(MvsdWindows.Foreground())
    dpi := A_ScreenDPI / 96
    App.UiScale := Min(dpi, (work.Bottom - work.Top - 76 * dpi) / 824,
        (work.Right - work.Left - 60 * dpi) / 680)
    App.ButtonStyles := Map()
    App.ButtonSubclass := CallbackCreate(OwnButtonSubclass, , 6)
    App.HoverButton := 0
    OnMessage(0x002B, DrawStyledButton)
    OnMessage(0x0200, ButtonMouseMove)
    OnMessage(0x02A3, ButtonMouseLeave)

    g := Gui("-MaximizeBox -DPIScale", APP_TITLE)
    App.Window := g
    g.BackColor := "F5F7FB"
    g.MarginX := 0
    g.MarginY := 0
    g.OnEvent("Close", (*) => ClosePanel())
    g.OnEvent("Escape", (*) => ClosePanel())
    g.OnEvent("Size", PanelSize)

    ; Ruhiger Kopfbereich mit eigenem Programm-Icon.
    try g.AddPicture(UiOptions("x28 y26 w44 h44 Icon1"), A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\App.ico")
    g.SetFont(UiFont("s23 w700 c17283F"), "Segoe UI")
    g.AddText(UiOptions("x86 y21 w380 h38 BackgroundTrans"), "MVSD Maus")
    g.SetFont(UiFont("s10 w400 c708097"), "Segoe UI")
    g.AddText(UiOptions("x88 y61 w440 h22 BackgroundTrans"), "Weniger Tasten. Mehr Kontrolle.")
    AddRoundedPanel(g, 589, 32, 63, 27, "EAF2F0", 10)
    g.SetFont(UiFont("s9 w600 c337365"), "Segoe UI")
    g.AddText(UiOptions("x589 y36 w63 h20 Center BackgroundTrans"), "v" APP_VERSION)
    g.AddText(UiOptions("x28 y96 w624 h1 BackgroundE2E8F0"))

    ; Modulstatus ist bewusst vom Spielmodus getrennt.
    AddCard(g, 28, 114, 624, 86)
    g.SetFont(UiFont("s18 w400 c8A99AC"), "Segoe UI")
    App.ModuleDot := g.AddText(UiOptions("x47 y131 w27 h35 BackgroundTrans"), "●")
    g.SetFont(UiFont("s13 w600 c17283F"), "Segoe UI")
    App.ModuleTitle := g.AddText(UiOptions("x83 y130 w400 h28 BackgroundTrans"), "")
    g.SetFont(UiFont("s9 w400 c708097"), "Segoe UI")
    App.ModuleDetail := g.AddText(UiOptions("x83 y163 w462 h25 BackgroundTrans"), "")
    App.BadgePanel := AddRoundedPanel(g, 523, 132, 110, 25, "EDF1F6", 9, "FFFFFF")
    g.SetFont(UiFont("s8 w600 c63758C"), "Segoe UI")
    App.ModuleBadge := g.AddText(UiOptions("x523 y137 w110 h18 Center BackgroundTrans"), "")

    g.SetFont(UiFont("s9 w600 c6B7B90"), "Segoe UI")
    g.AddText(UiOptions("x28 y220 w500 h20 BackgroundTrans"), "DEIN ABLAUF IM ROBLOX-FENSTER")
    for x in [28, 241, 454]
        AddCard(g, x, 248, 198, 112)

    AddRoundedPanel(g, 44, 263, 166, 32, "EDF0FC", 8, "FFFFFF")
    g.SetFont(UiFont("s12 w600 c5665A4"), "Segoe UI")
    App.ModeKeyCard := g.AddText(UiOptions("x47 y267 w160 h25 Center BackgroundTrans"), "F8")
    g.SetFont(UiFont("s10 w600 c26384F"), "Segoe UI")
    g.AddText(UiOptions("x44 y307 w170 h22 BackgroundTrans"), "Modus einschalten")
    g.SetFont(UiFont("s9 w400 c78879A"), "Segoe UI")
    g.AddText(UiOptions("x44 y334 w170 h21 BackgroundTrans"), "Wartet auf eine neue 1")

    AddRoundedPanel(g, 257, 263, 41, 32, "147F68", 8, "FFFFFF")
    g.SetFont(UiFont("s14 w600 cFFFFFF"), "Segoe UI")
    g.AddText(UiOptions("x257 y264 w41 h29 Center BackgroundTrans"), "1")
    g.SetFont(UiFont("s10 w600 c26384F"), "Segoe UI")
    g.AddText(UiOptions("x257 y307 w170 h22 BackgroundTrans"), "Messer wählen")
    g.SetFont(UiFont("s9 w400 c78879A"), "Segoe UI")
    g.AddText(UiOptions("x257 y334 w170 h21 BackgroundTrans"), "Linksklick wird zu E")

    AddRoundedPanel(g, 470, 263, 41, 32, "EDF1F6", 8, "FFFFFF")
    g.SetFont(UiFont("s14 w600 c50627B"), "Segoe UI")
    g.AddText(UiOptions("x470 y264 w41 h29 Center BackgroundTrans"), "2")
    g.SetFont(UiFont("s10 w600 c26384F"), "Segoe UI")
    g.AddText(UiOptions("x470 y307 w170 h22 BackgroundTrans"), "Gun wählen")
    g.SetFont(UiFont("s9 w400 c78879A"), "Segoe UI")
    g.AddText(UiOptions("x470 y334 w170 h21 BackgroundTrans"), "Linksklick wieder normal")

    AddRoundedPanel(g, 28, 374, 624, 47, "EAF0F7", 10)
    g.SetFont(UiFont("s9 w600 c526780"), "Segoe UI")
    App.ModeHelp := g.AddText(UiOptions("x44 y382 w592 h19 BackgroundTrans"), "")
    g.SetFont(UiFont("s9 w400 c7B8A9D"), "Segoe UI")
    g.AddText(UiOptions("x44 y401 w592 h18 BackgroundTrans"), "Danach bleibt die Maus normal, bis du den Modus und erneut 1 wählst.")

    g.SetFont(UiFont("s9 w600 c6B7B90"), "Segoe UI")
    g.AddText(UiOptions("x28 y441 w500 h20 BackgroundTrans"), "DEINE UMSCHALTTASTE")
    AddCard(g, 28, 469, 624, 65)
    g.SetFont(UiFont("s11 w400 c26384F"), "Segoe UI")
    App.KeyInput := g.AddHotkey(UiOptions("x44 y485 w382 h33"), App.ToggleKey)
    g.SetFont(UiFont("s10 w600"), "Segoe UI")
    AddStyledButton(g, "x443 y482 w193 h38", "Taste speichern", "soft", "FFFFFF").OnEvent("Click", SaveToggleKey)
    g.SetFont(UiFont("s9 w400 c78879A"), "Segoe UI")
    App.Feedback := g.AddText(UiOptions("x30 y542 w620 h21 BackgroundTrans"), "Feld anklicken, Taste drücken, speichern. Standard: F8.")

    ; Automatisches Emote-Modul – nur aktiv, wenn MVSD Modus EIN ist.
    g.SetFont(UiFont("s9 w600 c6B7B90"), "Segoe UI")
    g.AddText(UiOptions("x28 y574 w500 h20 BackgroundTrans"), "AUTOMATISCHES EMOTE BEIM SIEG")
    AddCard(g, 28, 596, 624, 92)

    g.SetFont(UiFont("s10 w600"), "Segoe UI")
    App.EmoteToggle := AddStyledButton(g, "x44 y611 w154 h34", "", "quiet")
    App.EmoteToggle.OnEvent("Click", EmoteToggleClick)
    g.SetFont(UiFont("s10 w600"), "Segoe UI")
    App.EmoteSlotButtons := Map()
    for spec in [{Slot: "top", Caption: "Oben", X: 212}, {Slot: "right", Caption: "Rechts", X: 312}, {Slot: "left", Caption: "Links", X: 412}, {Slot: "bottom", Caption: "Unten", X: 512}] {
        btn := AddStyledButton(g, "x" spec.X " y611 w84 h34", spec.Caption, "quiet")
        App.EmoteSlotButtons[spec.Slot] := btn
        btn.OnEvent("Click", MakeSlotHandler(spec.Slot))
    }
    g.SetFont(UiFont("s9 w400 c78879A"), "Segoe UI")
    App.EmoteHelp := g.AddText(UiOptions("x44 y652 w600 h26 BackgroundTrans"), "")

    g.SetFont(UiFont("s10 w600"), "Segoe UI")
    App.ModuleButton := AddStyledButton(g, "x28 y708 w414 h44", "", "primary")
    App.ModuleButton.OnEvent("Click", ModuleButtonClick)
    App.CloseButton := AddStyledButton(g, "x456 y708 w196 h44", "", "secondary")
    App.CloseButton.OnEvent("Click", (*) => ClosePanel())
    g.SetFont(UiFont("s9 w400 c7B8A9D"), "Segoe UI")
    App.ModuleFootnote := g.AddText(UiOptions("x30 y760 w620 h20 BackgroundTrans"), "")

    g.SetFont(UiFont("s9 w400"), "Segoe UI")
    AddStyledButton(g, "x22 y791 w139 h28", "Deinstallieren …", "quiet").OnEvent("Click", Uninstall)
    g.SetFont(UiFont("s8 w400 c8A97A8"), "Segoe UI")
    g.AddText(UiOptions("x176 y788 w476 h32 Right BackgroundTrans"), "Vor Chat / Menüs pausieren · Not-Aus: Strg + Umschalt + F12`nNur Tasten-Tracking · Keine Anti-Cheat- oder Bann-Garantie")
}

RenderPanel() {
    global App
    App.ModuleTitle.Text := App.Module ? "Modul aktiv" : "Modul ausgeschaltet"
    App.ModuleDetail.Text := App.Module ? "Läuft im Hintergrund. Der Spielmodus startet immer AUS."
        : "Einmal einschalten – danach läuft die Hilfe im Hintergrund."
    App.ModuleDot.SetFont("c" (App.Module ? "147F68" : "8A99AC"))
    App.BadgePanel.Value := "HBITMAP:" PanelBitmap(110, 25, App.Module ? "E9F5EF" : "EDF1F6", 9, "FFFFFF")
    App.ModuleBadge.SetFont("c" (App.Module ? "347960" : "63758C"))
    App.ModuleBadge.Text := App.Module ? "AUTOSTART EIN" : "AUTOSTART AUS"
    App.ModuleButton.Text := App.Module ? "Modul deaktivieren und beenden" : "Modul aktivieren und Autostart einschalten"
    SetButtonKind(App.ModuleButton, App.Module ? "danger" : "primary")
    App.CloseButton.Text := App.Module ? "In den Hintergrund" : "Fenster schließen"
    SetButtonKind(App.CloseButton, App.Module ? "primary" : "secondary")
    App.ModuleFootnote.Text := App.Module ? "Modul AUS beendet das Programm und entfernt den Autostart."
        : "Du entscheidest: Erst das Aktivieren richtet den Autostart ein."
    label := KeyLabel(App.ToggleKey)
    size := StrLen(label) > 18 ? 8 : StrLen(label) > 8 ? 10 : 12
    App.ModeKeyCard.SetFont(UiFont("s" size " w600 c5665A4"))
    App.ModeKeyCard.Text := label
    App.ModeHelp.Text := label " erneut oder ein Fensterwechsel: Modus vollständig AUS."

    ; Automatisches Emote beim Sieg
    App.EmoteToggle.Text := App.EmoteEnabled ? "EIN" : "AUS"
    SetButtonKind(App.EmoteToggle, App.EmoteEnabled ? "soft" : "secondary")
    for slot, btn in App.EmoteSlotButtons {
        selected := App.EmoteEnabled && slot = App.EmoteSlot
        SetButtonKind(btn, !App.EmoteEnabled ? "quiet" : selected ? "soft" : "secondary")
    }
    App.EmoteHelp.Text := App.EmoteEnabled
        ? "Einmal anlernen: Strg+Umschalt+F7 (Banner) und Strg+Umschalt+F6 (Rad). Danach automatisch, mit Sperre für W A S D + Leertaste."
        : "Standardmäßig ausgeschaltet. Erkennung greift nur im MVSD Modus."
}

AddCard(g, x, y, w, h) {
    return AddRoundedPanel(g, x, y, w, h, "FFFFFF", 14, "F5F7FB", "E1E7EF")
}

AddRoundedPanel(g, x, y, w, h, color, radius, surface := "F5F7FB", border := "") {
    bitmap := PanelBitmap(w, h, color, radius, surface, border)
    ; AutoHotkey übernimmt den Bitmap-Handle und gibt ihn mit dem Control frei.
    return g.AddPicture(UiOptions("x" x " y" y " w" w " h" h), "HBITMAP:" bitmap)
}

PanelBitmap(w, h, color, radius, surface := "F5F7FB", border := "") {
    global App
    w := Round(w * App.UiScale), h := Round(h * App.UiScale)
    radius := Round(radius * App.UiScale)
    if border = ""
        border := color
    screen := DllCall("GetDC", "Ptr", 0, "Ptr")
    dc := DllCall("CreateCompatibleDC", "Ptr", screen, "Ptr")
    bitmap := DllCall("CreateCompatibleBitmap", "Ptr", screen, "Int", w, "Int", h, "Ptr")
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", screen)
    previousBitmap := DllCall("SelectObject", "Ptr", dc, "Ptr", bitmap, "Ptr")
    background := DllCall("CreateSolidBrush", "UInt", ColorBgr(surface), "Ptr")
    fill := DllCall("CreateSolidBrush", "UInt", ColorBgr(color), "Ptr")
    pen := DllCall("CreatePen", "Int", 0, "Int", 1, "UInt", ColorBgr(border), "Ptr")
    previousBrush := DllCall("SelectObject", "Ptr", dc, "Ptr", fill, "Ptr")
    previousPen := DllCall("SelectObject", "Ptr", dc, "Ptr", pen, "Ptr")
    rect := Buffer(16, 0)
    NumPut("Int", w, "Int", h, rect, 8)
    DllCall("FillRect", "Ptr", dc, "Ptr", rect, "Ptr", background)
    DllCall("RoundRect", "Ptr", dc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", radius * 2, "Int", radius * 2)
    DllCall("SelectObject", "Ptr", dc, "Ptr", previousBrush)
    DllCall("SelectObject", "Ptr", dc, "Ptr", previousPen)
    DllCall("SelectObject", "Ptr", dc, "Ptr", previousBitmap)
    DllCall("DeleteObject", "Ptr", background)
    DllCall("DeleteObject", "Ptr", fill)
    DllCall("DeleteObject", "Ptr", pen)
    DllCall("DeleteDC", "Ptr", dc)
    return bitmap
}

AddStyledButton(g, options, caption, kind := "secondary", surface := "F5F7FB") {
    global App
    ctrl := g.AddButton(UiOptions(options), caption)
    App.ButtonStyles[ctrl.Hwnd] := {Kind: kind, Surface: surface}
    ; Nur eigene Oberflächen-Buttons. Der Dialogmanager darf BS_OWNERDRAW
    ; beim Fokuswechsel nicht wieder in einen Standard-Button umwandeln.
    DllCall("Comctl32\SetWindowSubclass", "Ptr", ctrl.Hwnd, "Ptr", App.ButtonSubclass, "UPtr", 1, "UPtr", 0)
    style := WinGetStyle("ahk_id " ctrl.Hwnd)
    DllCall("SetWindowLongPtrW", "Ptr", ctrl.Hwnd, "Int", -16, "Ptr", (style & ~0xF) | 0xB)
    return ctrl
}

OwnButtonSubclass(hwnd, msg, wParam, lParam, id, refData) {
    ; BM_SETSTYLE bzw. GWL_STYLE betreffen ausschließlich unser eigenes Control.
    if msg = 0xF4
        wParam := (wParam & ~0xF) | 0xB
    else if msg = 0x7C && (wParam & 0xFFFFFFFF) = 0xFFFFFFF0 {
        nextStyle := NumGet(lParam, 4, "UInt")
        NumPut("UInt", (nextStyle & ~0xF) | 0xB, lParam, 4)
    }
    return DllCall("Comctl32\DefSubclassProc", "Ptr", hwnd, "UInt", msg, "UPtr", wParam, "Ptr", lParam, "Ptr")
}

SetButtonKind(ctrl, kind) {
    global App
    App.ButtonStyles[ctrl.Hwnd].Kind := kind
    DllCall("InvalidateRect", "Ptr", ctrl.Hwnd, "Ptr", 0, "Int", true)
}

ColorBgr(hex) {
    rgb := Integer("0x" hex)
    return ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF)
}

ButtonPalette(kind, hover, pressed, disabled) {
    if disabled
        return {Fill: "E9EDF2", Border: "E0E5EC", Text: "97A3B4"}
    switch kind {
        case "primary":
            bg := pressed ? "0A6150" : hover ? "0F715D" : "147F68"
            return {Fill: bg, Border: bg, Text: "FFFFFF"}
        case "soft":
            return {Fill: pressed ? "CAE8DD" : hover ? "D9F0E7" : "EAF6F1", Border: "D6EBE2", Text: "236D57"}
        case "danger":
            return {Fill: pressed ? "F4DBDF" : hover ? "FBECEF" : "FFF7F8", Border: "EED5DB", Text: "A4475A"}
        case "quiet":
            return {Fill: hover ? "F9EDEF" : "F5F7FB", Border: hover ? "F9EDEF" : "F5F7FB", Text: hover ? "A4475A" : "8491A3"}
        default:
            return {Fill: pressed ? "E6EDF4" : hover ? "EEF3F8" : "FFFFFF", Border: "DDE5EF", Text: "4B5E78"}
    }
}

DrawStyledButton(wParam, lParam, msg, hwnd) {
    global App
    if !lParam
        return
    hOffset := A_PtrSize = 8 ? 24 : 20
    button := NumGet(lParam, hOffset, "Ptr")
    if !App.ButtonStyles.Has(button)
        return
    dc := NumGet(lParam, hOffset + A_PtrSize, "Ptr")
    rOffset := hOffset + A_PtrSize * 2
    left := NumGet(lParam, rOffset, "Int")
    top := NumGet(lParam, rOffset + 4, "Int")
    right := NumGet(lParam, rOffset + 8, "Int")
    bottom := NumGet(lParam, rOffset + 12, "Int")
    state := NumGet(lParam, 16, "UInt")
    info := App.ButtonStyles[button]
    palette := ButtonPalette(info.Kind, App.HoverButton = button, !!(state & 1), !!(state & 4))
    brush := DllCall("CreateSolidBrush", "UInt", ColorBgr(palette.Fill), "Ptr")
    pen := DllCall("CreatePen", "Int", 0, "Int", 1, "UInt", ColorBgr(palette.Border), "Ptr")
    surface := DllCall("CreateSolidBrush", "UInt", ColorBgr(info.Surface), "Ptr")
    oldBrush := DllCall("SelectObject", "Ptr", dc, "Ptr", brush, "Ptr")
    oldPen := DllCall("SelectObject", "Ptr", dc, "Ptr", pen, "Ptr")
    savedDc := DllCall("SaveDC", "Ptr", dc)
    try {
        DllCall("FillRect", "Ptr", dc, "Ptr", lParam + rOffset, "Ptr", surface)
        radius := Round(10 * App.UiScale)
        DllCall("RoundRect", "Ptr", dc, "Int", left, "Int", top, "Int", right, "Int", bottom, "Int", radius * 2, "Int", radius * 2)
        font := DllCall("SendMessageW", "Ptr", button, "UInt", 0x31, "UPtr", 0, "Ptr", 0, "Ptr")
        if font
            DllCall("SelectObject", "Ptr", dc, "Ptr", font)
        DllCall("SetBkMode", "Ptr", dc, "Int", 1)
        DllCall("SetTextColor", "Ptr", dc, "UInt", ColorBgr(palette.Text))
        caption := ControlGetText(button)
        DllCall("DrawTextW", "Ptr", dc, "Str", caption, "Int", -1, "Ptr", lParam + rOffset, "UInt", 0x25)
        if state & 0x10 {
            focus := Buffer(16, 0)
            pad := Round(5 * App.UiScale)
            NumPut("Int", left + pad, "Int", top + pad, "Int", right - pad, "Int", bottom - pad, focus)
            DllCall("DrawFocusRect", "Ptr", dc, "Ptr", focus)
        }
    } finally {
        if savedDc
            DllCall("RestoreDC", "Ptr", dc, "Int", savedDc)
        DllCall("SelectObject", "Ptr", dc, "Ptr", oldBrush)
        DllCall("SelectObject", "Ptr", dc, "Ptr", oldPen)
        DllCall("DeleteObject", "Ptr", surface)
        DllCall("DeleteObject", "Ptr", brush)
        DllCall("DeleteObject", "Ptr", pen)
    }
    return true
}

ButtonMouseMove(wParam, lParam, msg, hwnd) {
    global App
    if !App.ButtonStyles.Has(hwnd) || App.HoverButton = hwnd
        return
    previous := App.HoverButton
    App.HoverButton := hwnd
    if previous
        DllCall("InvalidateRect", "Ptr", previous, "Ptr", 0, "Int", false)
    DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", false)
    size := A_PtrSize = 8 ? 24 : 16
    tracking := Buffer(size, 0)
    NumPut("UInt", size, "UInt", 2, "Ptr", hwnd, tracking)
    DllCall("TrackMouseEvent", "Ptr", tracking)
}

ButtonMouseLeave(wParam, lParam, msg, hwnd) {
    global App
    if App.HoverButton = hwnd {
        App.HoverButton := 0
        DllCall("InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", false)
    }
}

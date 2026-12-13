; MVSD Maus 2.2 – Automatisches Emote beim Sieg.
; Lokale Entdeckung (Bildschirmfarben), keine Netzwerkverbindung, kein
; Spielspeicher, kein Roblox-Protokoll, keine Anti-Cheat-Umgehung.
;
; Die Erkennung arbeitet auf einer Bildschirmaufnahme des eigenen Fensters,
; nicht auf einzelnen PixelGetColor-Abfragen. Das ist schneller, exakt und
; liefert nebenbei echte Farbwerte fuer die Diagnose.

; Bildschirmaufnahme eines rechteckigen Bereichs.
class MvsdScreen {
    ; Nimmt den Bereich auf; liefert {Ptr, Width, Height, MemDC, Bitmap, ScreenDC}
    static Grab(x, y, w, h) {
        if (w < 1 || h < 1)
            return false
        ; Wichtig: Geraete-Handles (HDC) und Pufferzeiger werden als Ptr
        ; deklariert. Mit "Int" lehnt DllCall den Aufruf mit "Invalid arg type"
        ; ab - genau daran ist die erste Fassung gescheitert.
        hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
        if !hdcScreen
            return false
        memDC := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
        if !memDC {
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
            return false
        }
        ; BITMAPINFOHEADER: 32 Bit je Pixel, negative Hoehe = Zeilen von oben
        ; nach unten. biHeight ist ein LONG und darf deshalb nicht negiert
        ; werden, wenn h bereits als UInt uebergeben wird.
        bi := Buffer(40, 0)
        NumPut("UInt", 40, bi, 0)
        NumPut("Int", w, bi, 4)
        NumPut("Int", -h, bi, 8)
        NumPut("UShort", 1, bi, 12)
        NumPut("UShort", 32, bi, 14)
        NumPut("UInt", 0, bi, 16)   ; BI_RGB
        pBits := 0
        hbm := DllCall("CreateDIBSection", "Ptr", memDC, "Ptr", bi, "UInt", 0,
            "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
        if !hbm {
            DllCall("DeleteDC", "Ptr", memDC)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
            return false
        }
        old := DllCall("SelectObject", "Ptr", memDC, "Ptr", hbm, "Ptr")
        ; BitBlt: alle Koordinaten als Int, Handles als Ptr. SRCCOPY|CAPTUREBLT.
        ok := DllCall("BitBlt", "Ptr", memDC, "Int", 0, "Int", 0, "Int", w, "Int", h,
            "Ptr", hdcScreen, "Int", x, "Int", y, "UInt", 0x40CC0020, "Int")
        DllCall("SelectObject", "Ptr", memDC, "Ptr", old)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
        if !ok {
            DllCall("DeleteObject", "Ptr", hbm)
            DllCall("DeleteDC", "Ptr", memDC)
            return false
        }
        return {Ptr: pBits, Width: w, Height: h, MemDC: memDC, Bitmap: hbm}
    }

    static Free(snap) {
        if !snap
            return
        try DllCall("DeleteObject", "Ptr", snap.Bitmap)
        try DllCall("DeleteDC", "Ptr", snap.MemDC)
    }

    ; Farbe an einer Stelle der Aufnahme (0xRRGGBB wie PixelGetColor).
    static Pixel(snap, px, py) {
        if !snap || !snap.Ptr
            return -1
        px := Integer(px), py := Integer(py)
        if (px < 0 || py < 0 || px >= snap.Width || py >= snap.Height)
            return -1
        return NumGet(snap.Ptr, (py * snap.Width + px) * 4, "UInt") & 0xFFFFFF
    }
}

class EmoteDetect {
    ; Treffer der letzten Banner-Pruefung in zusammenhaengenden Zeilen.
    static LastRowsWithHits := 0
    ; Letzte Messwerte fuer die Diagnose.
    static LastHits := 0
    static LastWidth := 0
    static LastHeight := 0

    ; Farbregel fuer das gruene ROUND-WON-Banner. Bewusst weit gefasst; genaue
    ; Werte lassen sich ueber die Diagnose ermitteln und in Einstellungen.ini
    ; hinterlegen.
    static Rule := {RMin: 10, RMax: 140, GMin: 60, GMax: 220, BMin: 10, BMax: 140, MinHits: 6, MinRows: 2}

    ; Gibt {Left, Top, Width, Height} des CLIENT-Bereichs in physischen Pixeln.
    static ClientOf(hwnd) {
        try {
            cliprect := Buffer(16, 0)
            if !DllCall("GetClientRect", "Ptr", hwnd, "Ptr", cliprect)
                return false
            w := NumGet(cliprect, 8, "Int") - NumGet(cliprect, 0, "Int")
            h := NumGet(cliprect, 12, "Int") - NumGet(cliprect, 4, "Int")
            if (w < 100 || h < 100)
                return false
            ; Vor der Umrechnung auf physische Pixel umschalten, sonst liegen
            ; Fensterkoordinaten und Bildschirmfarben bei Skalierung daneben.
            try DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
            point := Buffer(8, 0)
            if !DllCall("ClientToScreen", "Ptr", hwnd, "Ptr", point)
                return false
            return {Left: NumGet(point, 0, "Int"), Top: NumGet(point, 4, "Int"), Width: w, Height: h}
        } catch {
            return false
        }
    }

    ; Sucht das gruene Banner in der oberen Fensterhaelfte.
    ; Rueckgabe: Trefferzahl. Zusatzwerte in LastRowsWithHits.
    static BannerHits(rect) {
        EmoteDetect.LastHits := 0
        EmoteDetect.LastRowsWithHits := 0
        EmoteDetect.LastWidth := rect.Width
        EmoteDetect.LastHeight := rect.Height
        band := EmoteDetect.BannerBand(rect)
        snap := MvsdScreen.Grab(band.X, band.Y, band.W, band.H)
        if !snap
            return 0
        rule := EmoteDetect.Rule
        step := max(6, Round(band.W / 80))
        total := 0
        rowsWithHits := 0
        y := 0
        while (y < snap.Height) {
            rowHits := 0
            x := 0
            while (x < snap.Width) {
                if EmoteDetect.IsBannerColor(MvsdScreen.Pixel(snap, x, y), rule)
                    rowHits++
                x += step
            }
            total += rowHits
            if (rowHits >= 3)
                rowsWithHits++
            y += step
        }
        MvsdScreen.Free(snap)
        EmoteDetect.LastHits := total
        EmoteDetect.LastRowsWithHits := rowsWithHits
        return total
    }

    ; Bereich, in dem das ROUND-WON-Banner liegen kann: obere Fensterhaelfte,
    ; mittlerer horizontaler Streifen. Bewusst grosszuegig, weil das Banner je
    ; nach Fenstergroesse und UI-Skalierung unterschiedlich sitzt.
    static BannerBand(rect) {
        return {X: rect.Left + Round(rect.Width * 0.15),
                Y: rect.Top + Round(rect.Height * 0.05),
                W: Round(rect.Width * 0.70),
                H: Round(rect.Height * 0.45)}
    }

    ; Gehoert die Farbe zum gruenen Banner?
    static IsBannerColor(color, rule) {
        if (color < 0)
            return false
        r := color & 0xFF
        g := (color >> 8) & 0xFF
        b := (color >> 16) & 0xFF
        if (r < rule.RMin || r > rule.RMax)
            return false
        if (g < rule.GMin || g > rule.GMax)
            return false
        if (b < rule.BMin || b > rule.BMax)
            return false
        ; Gruen muss klar dominieren.
        return (g >= r + 20) && (g >= b + 15)
    }

    ; Findet das dunkle Emote-Panel-Menue; liefert {MinX, MinY, MaxX, MaxY, Hits} oder false.
    static PanelBBox(rect) {
        band := {X: rect.Left + Round(rect.Width * 0.28),
                 Y: rect.Top + Round(rect.Height * 0.22),
                 W: Round(rect.Width * 0.44),
                 H: Round(rect.Height * 0.56)}
        snap := MvsdScreen.Grab(band.X, band.Y, band.W, band.H)
        if !snap
            return false
        step := max(5, Round(band.W / 90))
        hits := 0
        minX := 2147483647, maxX := -1, minY := 2147483647, maxY := -1
        y := 0
        while (y < snap.Height) {
            x := 0
            while (x < snap.Width) {
                color := MvsdScreen.Pixel(snap, x, y)
                r := color & 0xFF
                g := (color >> 8) & 0xFF
                b := (color >> 16) & 0xFF
                ; dunkler Ring / dunkle Kreisflaeche
                if (r < 70 && g < 90 && b < 70) {
                    hits++
                    if (x < minX)
                        minX := x
                    if (x > maxX)
                        maxX := x
                    if (y < minY)
                        minY := y
                    if (y > maxY)
                        maxY := y
                }
                x += step
            }
            y += step
        }
        MvsdScreen.Free(snap)
        if (hits < 40)
            return false
        return {MinX: minX + band.X, MinY: minY + band.Y, MaxX: maxX + band.X, MaxY: maxY + band.Y, Hits: hits}
    }

    ; Kreiszentrum + Radius aus dem erkannten Panel-Bereich.
    static PanelCenter(box) {
        cx := Round((box.MinX + box.MaxX) / 2)
        cy := Round((box.MinY + box.MaxY) / 2)
        r := (box.MaxX - box.MinX + box.MaxY - box.MinY) / 4
        return {X: cx, Y: cy, R: r}
    }

    ; Klickpunkt fuer den gewaehlten Slot (Oben/Rechts/Links/Unten).
    static SlotPoint(center, radius, slot) {
        d := Round(1.06 * radius)
        switch slot {
            case "top":
                return {X: center.X, Y: center.Y - d}
            case "right":
                return {X: center.X + d, Y: center.Y}
            case "bottom":
                return {X: center.X, Y: center.Y + d}
            default:
                return {X: center.X - d, Y: center.Y}
        }
    }

    ; Uebernimmt eine Farbregel aus der INI, falls vorhanden.
    static LoadRule(ini, section) {
        names := {RMin: "BannerRMin", RMax: "BannerRMax", GMin: "BannerGMin",
                  GMax: "BannerGMax", BMin: "BannerBMin", BMax: "BannerBMax",
                  MinHits: "BannerMinHits", MinRows: "BannerMinRows"}
        for key, value in names {
            try {
                raw := IniRead(ini, section, value, "")
                if (raw != "" && IsInteger(raw))
                    EmoteDetect.Rule.%key% := Integer(raw)
            }
        }
    }
}

; MVSD Maus 2.5 – Automatisches Emote beim Sieg.
; Lokale Entdeckung (Bildschirmfarben), keine Netzwerkverbindung, kein
; Spielspeicher, kein Roblox-Protokoll, keine Anti-Cheat-Umgehung.
;
; Warum die Erkennung neu gebaut wurde:
; Die alte Fassung zaehlte einzelne gruene Bildpunkte in einem riesigen
; Bereich (15-85 % Breite, 5-50 % Hoehe). Gruene Buesche, Gras, Farne und
; HUD-Elemente lieferten damit schon ohne Banner genug Treffer - das Rad ging
; mitten in der Runde auf. Gleichzeitig reichte ein einzelner Messpunkt nicht,
; um das echte Banner sicher zu erkennen.
;
; Neue Grundlage: Das Banner ist ein FLACHES, BREITES Rechteck mit einem
; einzigen Farbton. Gesucht wird deshalb der laengste zusammenhaengende Lauf
; gleichfarbiger Punkte je Zeile (Toleranz je Kanal) und daraus ein Block aus
; mehreren Zeilen. Gras ist strukturiert und bricht den Lauf sofort ab. Zusaetzlich
; muss das Muster mehrere Messungen lang stehen (kein Zufallstreffer) und vorher
; eine Weile abwesend gewesen sein (kein Dauerfeuer).
;
; Zusatz: Mit Strg+Umschalt+F7 wird das Banner einmal "angelernt": Farbe,
; Position und Hoehe aus dem echten Bildschirm. Danach sucht die Erkennung nur
; noch an dieser Stelle nach genau dieser Farbe.

; Bildschirmaufnahme eines rechteckigen Bereichs.
class MvsdScreen {
    ; Nimmt den Bereich auf; liefert {Ptr, Width, Height, MemDC, Bitmap}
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
        ; nach unten.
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

    ; Verkleinerte Aufnahme (cols x rows). Ein einziger StretchBlt statt
    ; tausender Pixelabfragen - damit laesst sich "hat sich das Bild geaendert"
    ; im 60-ms-Takt messen, ohne das Spiel zu bremsen.
    static SampleGrid(x, y, w, h, cols, rows) {
        if (w < 1 || h < 1 || cols < 1 || rows < 1)
            return false
        hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
        if !hdcScreen
            return false
        memDC := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
        if !memDC {
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
            return false
        }
        bi := Buffer(40, 0)
        NumPut("UInt", 40, bi, 0)
        NumPut("Int", cols, bi, 4)
        NumPut("Int", -rows, bi, 8)
        NumPut("UShort", 1, bi, 12)
        NumPut("UShort", 32, bi, 14)
        NumPut("UInt", 0, bi, 16)
        pBits := 0
        hbm := DllCall("CreateDIBSection", "Ptr", memDC, "Ptr", bi, "UInt", 0,
            "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
        if !hbm {
            DllCall("DeleteDC", "Ptr", memDC)
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
            return false
        }
        old := DllCall("SelectObject", "Ptr", memDC, "Ptr", hbm, "Ptr")
        ; HALFTONE (4) mittelt die Farben beim Verkleinern.
        DllCall("SetStretchBltMode", "Ptr", memDC, "Int", 4)
        ok := DllCall("StretchBlt", "Ptr", memDC, "Int", 0, "Int", 0, "Int", cols, "Int", rows,
            "Ptr", hdcScreen, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x00CC0020, "Int")
        DllCall("SelectObject", "Ptr", memDC, "Ptr", old)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
        out := false
        if ok {
            out := []
            row := 0
            while (row < rows) {
                col := 0
                while (col < cols) {
                    out.Push(NumGet(pBits, (row * cols + col) * 4, "UInt") & 0xFFFFFF)
                    col++
                }
                row++
            }
        }
        DllCall("DeleteObject", "Ptr", hbm)
        DllCall("DeleteDC", "Ptr", memDC)
        return out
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
    ; Werte der letzten Pruefung - fuer Diagnose und Protokoll.
    static LastFound := false
    static LastRows := 0
    static LastRunPct := 0
    static LastColor := 0
    static LastWhere := ""
    static LastRelY := 0
    static LastRelH := 0

    ; Grundregeln. Tol = Farbtoleranz je Kanal, MinRows = zusammenhaengende
    ; Zeilen, MinRunPct = Anteil der Breite, den der Lauf fuellen muss.
    static Rule := {Tol: 9, MinRows: 4, MinRunPct: 45, MinHoldMs: 350, MinQuietMs: 1200, CooldownMs: 5000}

    ; Angelerntes Banner (leer = automatische Suche).
    static Learned := {Has: false, R: 0, G: 0, B: 0, Tol: 18, RelY: 0, RelH: 0}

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

    ; Suchbereich relativ zum Client. Gelernt: nur die gelernte Zone
    ; (mit etwas Rand). Sonst: obere 58 % des Fensters - dort sitzt das
    ; ROUND-WON-Banner, waehrend die gruene Lebensanzeige unten aussen vor
    ; bleibt.
    static SearchArea(rect) {
        if EmoteDetect.Learned.Has {
            l := EmoteDetect.Learned
            y0 := l.RelY - 0.06
            y1 := l.RelY + l.RelH + 0.06
            if (y0 < 0)
                y0 := 0
            if (y1 > 0.9)
                y1 := 0.9
            return {Left: rect.Left + Round(rect.Width * 0.08),
                    Top: rect.Top + Round(rect.Height * y0),
                    Width: Round(rect.Width * 0.84),
                    Height: max(24, Round(rect.Height * (y1 - y0)))}
        }
        return {Left: rect.Left + Round(rect.Width * 0.06),
                Top: rect.Top + Round(rect.Height * 0.03),
                Width: Round(rect.Width * 0.88),
                Height: Round(rect.Height * 0.55)}
    }

    static NearColor(a, b, tol) {
        if (a < 0 || b < 0)
            return false
        return Abs((a & 0xFF) - (b & 0xFF)) <= tol
            && Abs(((a >> 8) & 0xFF) - ((b >> 8) & 0xFF)) <= tol
            && Abs(((a >> 16) & 0xFF) - ((b >> 16) & 0xFF)) <= tol
    }

    static RgbOf(color) {
        return {R: color & 0xFF, G: (color >> 8) & 0xFF, B: (color >> 16) & 0xFF}
    }

    static ColorText(color) {
        rgb := EmoteDetect.RgbOf(color)
        return Format("R{:3} G{:3} B{:3}", rgb.R, rgb.G, rgb.B)
    }

    ; Sucht das Banner. Rueckgabe true/false; Messwerte stehen in den
    ; Last*-Feldern.
    static Scan(rect) {
        EmoteDetect.LastFound := false
        EmoteDetect.LastRows := 0
        EmoteDetect.LastRunPct := 0
        EmoteDetect.LastWhere := "keine Messung"
        EmoteDetect.LastRelY := 0
        EmoteDetect.LastRelH := 0
        area := EmoteDetect.SearchArea(rect)
        snap := MvsdScreen.Grab(area.Left, area.Top, area.Width, area.Height)
        if !snap {
            EmoteDetect.LastWhere := "Aufnahme fehlgeschlagen"
            return false
        }
        rule := EmoteDetect.Rule
        stepX := max(3, Round(area.Width / 96))
        stepY := max(3, Round(area.Height / 44))
        ; Zeilenweise den laengsten gleichfarbigen Lauf suchen. Der Vergleich
        ; laeuft immer gegen die Farbe am Laufanfang, damit die Toleranz nicht
        ; ueber die Zeile hinweg "wandert".
        rowInfo := []
        y := 0
        while (y < snap.Height) {
            runLen := 0
            best := 0
            runColor := -1
            runStart := 0
            bestStart := 0
            bestEnd := 0
            bestColor := -1
            x := 0
            while (x < snap.Width) {
                color := MvsdScreen.Pixel(snap, x, y)
                if (runColor >= 0 && EmoteDetect.NearColor(color, runColor, rule.Tol)) {
                    runLen++
                } else {
                    runColor := color
                    runLen := 1
                    runStart := x
                }
                if (runLen > best) {
                    best := runLen
                    bestStart := runStart
                    bestEnd := x
                    bestColor := runColor
                }
                x += stepX
            }
            if (best >= 3) {
                pct := Round(100 * (bestEnd - bestStart) / snap.Width)
                if (pct >= rule.MinRunPct)
                    rowInfo.Push({Y: y, Pct: pct, Color: bestColor})
            }
            y += stepY
        }
        snapHeight := snap.Height
        MvsdScreen.Free(snap)

        ; Gruppiert aufeinanderfolgende Zeilen gleicher Farbe.
        bestCount := 0
        bestFrom := 0
        bestTo := 0
        i := 1
        while (i <= rowInfo.Length) {
            j := i
            while (j < rowInfo.Length
                && (rowInfo[j + 1].Y - rowInfo[j].Y) <= (stepY * 2)
                && EmoteDetect.NearColor(rowInfo[j + 1].Color, rowInfo[i].Color, rule.Tol * 2))
                j++
            if ((j - i + 1) > bestCount) {
                bestCount := j - i + 1
                bestFrom := i
                bestTo := j
            }
            i := j + 1
        }
        if (bestCount < rule.MinRows) {
            EmoteDetect.LastRows := bestCount
            EmoteDetect.LastWhere := "zu wenige zusammenhaengende Zeilen (" bestCount " von " rule.MinRows ")"
            return false
        }
        first := rowInfo[bestFrom]
        pct := first.Pct
        ; Gelerntes Banner: Farbe muss dazu passen.
        if EmoteDetect.Learned.Has {
            l := EmoteDetect.Learned
            rgb := EmoteDetect.RgbOf(first.Color)
            if (Abs(rgb.R - l.R) > l.Tol || Abs(rgb.G - l.G) > l.Tol || Abs(rgb.B - l.B) > l.Tol) {
                EmoteDetect.LastRows := bestCount
                EmoteDetect.LastWhere := "Farbe weicht vom gelernten Banner ab"
                return false
            }
        }
        EmoteDetect.LastFound := true
        EmoteDetect.LastRows := bestCount
        EmoteDetect.LastRunPct := pct
        EmoteDetect.LastColor := first.Color
        EmoteDetect.LastWhere := "erkannt"
        EmoteDetect.LastRelY := (area.Top - rect.Top + first.Y) / rect.Height
        EmoteDetect.LastRelH := (bestCount * stepY) / rect.Height
        return true
    }

    ; Lernt das Banner aus dem aktuellen Bild (waehrend es sichtbar ist).
    ; Liefert {Ok: bool, Text: Beschreibung}.
    static Learn(rect) {
        wasLearned := EmoteDetect.Learned.Has
        EmoteDetect.Learned.Has := false
        found := EmoteDetect.Scan(rect)
        EmoteDetect.Learned.Has := wasLearned
        if !found
            return {Ok: false, Text: "Kein Banner gefunden (" EmoteDetect.LastWhere "). Bitte druecken, solange das Sieg-Banner sichtbar ist."}
        rgb := EmoteDetect.RgbOf(EmoteDetect.LastColor)
        EmoteDetect.Learned := {Has: true, R: rgb.R, G: rgb.G, B: rgb.B, Tol: 18,
            RelY: EmoteDetect.LastRelY, RelH: EmoteDetect.LastRelH}
        return {Ok: true, Text: "Banner gelernt: " EmoteDetect.ColorText(EmoteDetect.LastColor)
            . ", Hoehe " EmoteDetect.LastRows " Zeilen, Position "
            . Round(EmoteDetect.LastRelY * 100) "% von oben."}
    }

    ; Anteil der Messpunkte, die sich gegenueber der Referenz geaendert haben.
    ; Damit wird erkannt, ob das Emote-Rad offen ist, ohne dessen Form zu raten.
    static ChangedPct(rect, baseline, tol := 24) {
        now := MvsdScreen.SampleGrid(rect.Left, rect.Top, rect.Width, rect.Height, 24, 14)
        if !now || !IsObject(baseline) || now.Length != baseline.Length
            return 0
        diff := 0
        for i, color in now {
            if !EmoteDetect.NearColor(color, baseline[i], tol)
                diff++
        }
        return Round(100 * diff / now.Length)
    }

    static Sample(rect) {
        return MvsdScreen.SampleGrid(rect.Left, rect.Top, rect.Width, rect.Height, 24, 14)
    }

    ; Bereich, in dem das ROUND-WON-Banner liegen kann (nur noch fuer die
    ; Diagnose-Rasteranzeige gedacht).
    static BannerBand(rect) {
        area := EmoteDetect.SearchArea(rect)
        return {X: area.Left, Y: area.Top, W: area.Width, H: area.Height}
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

    static PanelCenter(box) {
        cx := Round((box.MinX + box.MaxX) / 2)
        cy := Round((box.MinY + box.MaxY) / 2)
        r := (box.MaxX - box.MinX + box.MaxY - box.MinY) / 4
        return {X: cx, Y: cy, R: r}
    }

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

    ; Uebernimmt Regel und gelerntes Banner aus der INI.
    static LoadRule(ini, section) {
        ; Alte Schluesselnamen bleiben lesbar, damit vorhandene Einstellungen
        ; nicht wirkungslos werden.
        try {
            raw := IniRead(ini, section, "BannerTol", "")
            if (raw != "" && IsInteger(raw))
                EmoteDetect.Rule.Tol := Integer(raw)
        }
        for key, name in {MinRows: "BannerMinRows", MinRunPct: "BannerMinRunPct",
                          MinHoldMs: "BannerMinHold", MinQuietMs: "BannerMinQuiet",
                          CooldownMs: "BannerCooldown"} {
            try {
                raw := IniRead(ini, section, name, "")
                if (raw != "" && IsInteger(raw))
                    EmoteDetect.Rule.%key% := Integer(raw)
            }
        }
        ; Gelerntes Banner: nur uebernehmen, wenn alle Werte da und plausibel sind.
        try {
            r := IniRead(ini, section, "BannerR", "")
            g := IniRead(ini, section, "BannerG", "")
            b := IniRead(ini, section, "BannerB", "")
            relY := IniRead(ini, section, "BannerRelY", "")
            relH := IniRead(ini, section, "BannerRelH", "")
            if (r != "" && g != "" && b != "" && relY != "" && relH != "")
                EmoteDetect.SetLearned(Integer(r), Integer(g), Integer(b), relY + 0, relH + 0)
        }
    }

    static SetLearned(r, g, b, relY, relH) {
        if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255 || relH <= 0 || relY < 0 || relY > 1)
            return false
        EmoteDetect.Learned := {Has: true, R: r, G: g, B: b, Tol: 18, RelY: relY, RelH: relH}
        return true
    }

    static LearnText() {
        if !EmoteDetect.Learned.Has
            return "kein Banner angelernt - automatische Suche"
        l := EmoteDetect.Learned
        return Format("gelernt: R{} G{} B{}, ab {}% Hoehe", l.R, l.G, l.B, Round(l.RelY * 100))
    }
}

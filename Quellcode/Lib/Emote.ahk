; MVSD Maus 2.2 – Automatisches Emote beim Sieg.
; Lokale Entdeckung (Pixelsuche), keine Netzwerkverbindung, kein Spielspeicher,
; kein Roblox-Protokoll, keine Anti-Cheat-Umgehung.
;
; Die grüne „ROUND WON“-Meldung wird über einen Farb-Scan im oberen mittleren
; Bereich des Roblox-Fensters erkannt. Das Emote-Panel wird über das dunkle
; kreisförmige Menü in der Fenstermitte erkannt. Beide Erkennungen sind
; best effort und beruhen auf den Farbmustern in den Screenshots.

class EmoteDetect {
    ; Treffer der letzten Banner-Pruefung in zusammenhaengenden Zeilen.
    static LastRowsWithHits := 0

    ; Farbregel fuer das gruene ROUND-WON-Banner. Die Standardwerte sind
    ; bewusst weit gefasst: ein zu enger Bereich war der Grund, warum das
    ; Banner nie erkannt wurde. Feineinstellung ueber die Diagnose.
    static Rule := {RMin: 10, RMax: 120, GMin: 65, GMax: 210, BMin: 20, BMax: 130, MinHits: 8}

    ; Gibt {Left, Top, Width, Height} des CLIENT-Bereichs in Bildschirmkoordinaten zurück.
    static ClientOf(hwnd) {
        try {
            cliprect := Buffer(16, 0)
            if !DllCall("GetClientRect", "Ptr", hwnd, "Ptr", cliprect)
                return false
            w := NumGet(cliprect, 8, "Int") - NumGet(cliprect, 0, "Int")
            h := NumGet(cliprect, 12, "Int") - NumGet(cliprect, 4, "Int")
            if w < 100 || h < 100
                return false
            point := Buffer(8, 0)
            if !DllCall("ClientToScreen", "Ptr", hwnd, "Ptr", point)
                return false
            x := NumGet(point, 0, "Int")
            y := NumGet(point, 4, "Int")
            return {Left: x, Top: y, Width: w, Height: h}
        } catch {
            return false
        }
    }

    ; Erkennung des gruenen ROUND-WON-Banners.
    ; Suchbereich bewusst gross: das Banner sitzt je nach Fenstergroesse und
    ; Skalierung unterschiedlich hoch. Zusaetzlich muss das Muster ueber
    ; mehrere Zeilen zusammenhaengen, damit einzelne gruene Bildpunkte (Gras,
    ; Himmel, Vegetation) nicht ausreichen.
    static BannerHits(rect) {
        step := max(14, Round(rect.Width / 46))
        x0 := rect.Left + Round(rect.Width * 0.26)
        x1 := rect.Left + Round(rect.Width * 0.74)
        y0 := rect.Top + Round(rect.Height * 0.08)
        y1 := rect.Top + Round(rect.Height * 0.42)
        rule := EmoteDetect.Rule
        total := 0
        rowsWithHits := 0
        y := y0
        while y <= y1 {
            rowHits := 0
            x := x0
            while x <= x1 {
                try {
                    if EmoteDetect.IsBannerColor(PixelGetColor(x, y), rule)
                        rowHits++
                }
                x += step
            }
            total += rowHits
            if (rowHits >= 3)
                rowsWithHits++
            y += step
        }
        ; Der zweite Rueckgabewert steckt in einer Eigenschaft, damit die
        ; Signatur fuer den Aufrufer einfach bleibt.
        EmoteDetect.LastRowsWithHits := rowsWithHits
        return total
    }

    ; Gehoert die Farbe zum gruenen Banner?
    static IsBannerColor(color, rule) {
        r := color & 0xFF
        g := (color >> 8) & 0xFF
        b := (color >> 16) & 0xFF
        if (r < rule.RMin || r > rule.RMax)
            return false
        if (g < rule.GMin || g > rule.GMax)
            return false
        if (b < rule.BMin || b > rule.BMax)
            return false
        ; Gruen muss gegen Rot und Blau klar dominieren.
        return (g >= r + 20) && (g >= b + 10)
    }

    ; Uebernimmt eine Farbregel aus der INI, falls vorhanden.
    static LoadRule(ini, section) {
        for key, value in {RMin: "BannerRMin", RMax: "BannerRMax", GMin: "BannerGMin",
                           GMax: "BannerGMax", BMin: "BannerBMin", BMax: "BannerBMax",
                           MinHits: "BannerMinHits"} {
            try {
                raw := IniRead(ini, section, value, "")
                if (raw != "" && IsInteger(raw))
                    EmoteDetect.Rule.%key% := Integer(raw)
            }
        }
    }

    ; Findet das dunkle Emote-Panel-Menü; liefert {MinX, MinY, MaxX, MaxY, Hits} oder false.
    static PanelBBox(rect) {
        step := max(10, Round(rect.Width / 75))
        x0 := rect.Left + Round(rect.Width * 0.32)
        x1 := rect.Left + Round(rect.Width * 0.68)
        y0 := rect.Top + Round(rect.Height * 0.26)
        y1 := rect.Top + Round(rect.Height * 0.70)
        hits := 0
        minX := 2147483647, maxX := -1, minY := 2147483647, maxY := -1
        y := y0
        while y <= y1 {
            x := x0
            while x <= x1 {
                try {
                    color := PixelGetColor(x, y)
                    r := color & 0xFF
                    g := (color >> 8) & 0xFF
                    b := (color >> 16) & 0xFF
                    ; dunkelgrünes Ring- und Kreis-Fill
                    if r < 50 && g < 68 && b < 45 {
                        hits++
                        if x < minX
                            minX := x
                        if x > maxX
                            maxX := x
                        if y < minY
                            minY := y
                        if y > maxY
                            maxY := y
                    }
                }
                x += step
            }
            y += step
        }
        if hits < 60
            return false
        return {MinX: minX, MinY: minY, MaxX: maxX, MaxY: maxY, Hits: hits}
    }

    ; Kreiszentrum + Radius aus dem erkannten Panel-Bereich.
    static PanelCenter(box) {
        cx := Round((box.MinX + box.MaxX) / 2)
        cy := Round((box.MinY + box.MaxY) / 2)
        r := (box.MaxX - box.MinX + box.MaxY - box.MinY) / 4
        return {X: cx, Y: cy, R: r}
    }

    ; Klickpunkt für den gewählten Slot (Oben/Rechts/Links/Unten).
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
}

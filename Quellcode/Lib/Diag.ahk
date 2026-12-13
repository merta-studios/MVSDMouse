; MVSD Maus – Diagnose der Sieg-Erkennung.
;
; Zweck: Statt zu raten, welche Farben das ROUND-WON-Banner im eigenen Fenster
; hat, wird der erkannte Bereich Zeile fuer Zeile gescannt und als Text
; protokolliert. Die Ausgabe landet in "%TEMP%\MVSD-Diagnose.txt", in der
; Zwischenablage und laesst sich direkt zurueckkopieren.
;
; Kein Netzwerk, kein Spielspeicher, nur Bildschirmfarben des eigenen Fensters.

class MvsdDiag {
    ; Erzeugt einen Bericht fuer das angegebene Fenster.
    static Report(hwnd) {
        rect := EmoteDetect.ClientOf(hwnd)
        if !rect
            return ["Fenster nicht lesbar (Client-Bereich nicht bestimmbar)."]
        out := []
        out.Push("MVSD Maus - Diagnose der Sieg-Erkennung")
        out.Push("Fensterbereich: " rect.Width " x " rect.Height " bei " rect.Left "," rect.Top)
        out.Push("")
        out.Push("1) Banner-Bereich (oben mittig, 38-62 % Breite, 16-26 % Hoehe)")
        for line in MvsdDiag.Grid(rect, 0.38, 0.62, 0.16, 0.26)
            out.Push(line)
        out.Push("   Treffer mit aktueller Farbregel: " EmoteDetect.BannerHits(rect) " (noetig: 10)")
        out.Push("")
        out.Push("2) Breiter Bereich (oben mittig, 30-70 % Breite, 10-35 % Hoehe)")
        out.Push("   Haeufigste Farben:")
        for line in MvsdDiag.TopColors(rect, 0.30, 0.70, 0.10, 0.35, 10)
            out.Push("   " line)
        out.Push("")
        out.Push("3) Emote-Panel-Bereich (Mitte, 32-68 % Breite, 26-70 % Hoehe)")
        box := EmoteDetect.PanelBBox(rect)
        if box
            out.Push("   erkannt: " box.MinX "," box.MinY " bis " box.MaxX "," box.MaxY " (" box.Hits " Treffer)")
        else
            out.Push("   nicht erkannt")
        out.Push("")
        out.Push("4) Farben der Zeilenmitte im Banner-Bereich")
        for line in MvsdDiag.CenterLine(rect, 0.16, 0.26)
            out.Push("   " line)
        return out
    }

    ; Grobes Farbmuster: je Zelle ein Zeichen.
    static Grid(rect, fx0, fx1, fy0, fy1) {
        step := max(12, Round(rect.Width / 60))
        x0 := rect.Left + Round(rect.Width * fx0)
        x1 := rect.Left + Round(rect.Width * fx1)
        y0 := rect.Top + Round(rect.Height * fy0)
        y1 := rect.Top + Round(rect.Height * fy1)
        rows := []
        y := y0
        while y <= y1 {
            row := ""
            x := x0
            while x <= x1 {
                try {
                    row .= MvsdDiag.Symbol(PixelGetColor(x, y))
                } catch {
                    row .= "?"
                }
                x += step
            }
            rows.Push("   " row "   y=" y)
            y += step
        }
        return rows
    }

    ; G = gruen, D = dunkel, W = hell, . = sonstiges
    static Symbol(color) {
        r := color & 0xFF
        g := (color >> 8) & 0xFF
        b := (color >> 16) & 0xFF
        if (g > 70 && g > r + 25 && g > b + 15)
            return "G"
        if (r < 60 && g < 70 && b < 60)
            return "D"
        if (r > 190 && g > 190 && b > 190)
            return "W"
        return "."
    }

    ; Haeufigste Farben im Bereich, absteigend nach Anzahl.
    static TopColors(rect, fx0, fx1, fy0, fy1, limit) {
        step := max(14, Round(rect.Width / 55))
        x0 := rect.Left + Round(rect.Width * fx0)
        x1 := rect.Left + Round(rect.Width * fx1)
        y0 := rect.Top + Round(rect.Height * fy0)
        y1 := rect.Top + Round(rect.Height * fy1)
        counts := Map()
        y := y0
        while y <= y1 {
            x := x0
            while x <= x1 {
                try {
                    key := MvsdDiag.Round8(PixelGetColor(x, y))
                    counts[key] := counts.Has(key) ? counts[key] + 1 : 1
                }
                x += step
            }
            y += step
        }
        pairs := []
        for key, n in counts
            pairs.Push([n, key])
        result := []
        Loop min(limit, pairs.Length) {
            best := 1
            Loop pairs.Length {
                if (pairs[A_Index][1] > pairs[best][1])
                    best := A_Index
            }
            item := pairs[best]
            result.Push(MvsdDiag.ToRgb(item[2]) "  (" item[1] " Messpunkte)")
            pairs.RemoveAt(best)
        }
        return result
    }

    static Round8(color) {
        r := ((color & 0xFF) >> 3) << 3
        g := (((color >> 8) & 0xFF) >> 3) << 3
        b := (((color >> 16) & 0xFF) >> 3) << 3
        return r | (g << 8) | (b << 16)
    }

    static ToRgb(color) {
        r := color & 0xFF
        g := (color >> 8) & 0xFF
        b := (color >> 16) & 0xFF
        return Format("R{:3} G{:3} B{:3}  #{:02X}{:02X}{:02X}", r, g, b, r, g, b)
    }

    ; Farben entlang der horizontalen Mittellinie des Banner-Bereichs.
    static CenterLine(rect, fy0, fy1) {
        y := rect.Top + Round(rect.Height * (fy0 + fy1) / 2)
        step := max(20, Round(rect.Width / 24))
        x := rect.Left + Round(rect.Width * 0.30)
        parts := []
        limit := rect.Left + Round(rect.Width * 0.70)
        while x <= limit {
            try {
                parts.Push(MvsdDiag.ToRgb(PixelGetColor(x, y)))
            } catch {
                parts.Push("?")
            }
            x += step
        }
        return parts
    }

    ; Schreibt den Bericht als Datei und in die Zwischenablage.
    static Save(hwnd) {
        lines := MvsdDiag.Report(hwnd)
        text := ""
        for line in lines
            text .= line "`r`n"
        path := A_Temp "\MVSD-Diagnose.txt"
        try {
            if FileExist(path)
                FileDelete(path)
            FileAppend(text, path, "UTF-8")
        }
        try A_Clipboard := text
        return {Text: text, Path: path}
    }
}

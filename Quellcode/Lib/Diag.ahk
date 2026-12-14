; MVSD Maus – Diagnose der Sieg-Erkennung.
;
; Statt zu raten, welche Farben das ROUND-WON-Banner im eigenen Fenster hat,
; wird der Bereich aufgenommen und ausgewertet. Die Ausgabe landet in
; "%TEMP%\MVSD-Diagnose.txt" und in der Zwischenablage.
;
; Kein Netzwerk, kein Spielspeicher, nur Bildschirmfarben des eigenen Fensters.

class MvsdDiag {
    static Report(hwnd, learnText := "") {
        rect := EmoteDetect.ClientOf(hwnd)
        out := []
        out.Push("MVSD Maus - Diagnose der Sieg-Erkennung")
        out.Push("Version: " (A_IsCompiled ? FileGetVersion(A_ScriptFullPath) : "Quelllauf"))
        out.Push("Bildschirm: " A_ScreenWidth " x " A_ScreenHeight " bei " A_ScreenDPI " DPI")
        if !rect {
            out.Push("FEHLER: Fensterbereich konnte nicht bestimmt werden.")
            return out
        }
        out.Push("Fensterbereich: " rect.Width " x " rect.Height " bei " rect.Left "," rect.Top)
        out.Push("Lernstand: " (learnText != "" ? learnText : EmoteDetect.LearnText()))
        out.Push("")
        out.Push("0) Selbsttest der Bildschirmaufnahme")
        snap := MvsdScreen.Grab(rect.Left, rect.Top, 200, 120)
        if !snap {
            out.Push("   FEHLER: Aufnahme nicht moeglich. Die Erkennung kann so nicht arbeiten.")
        } else {
            edge := MvsdScreen.Pixel(snap, 0, 0)
            mid := MvsdScreen.Pixel(snap, 100, 60)
            out.Push("   Aufnahme OK: 200x120, Ecke " MvsdDiag.ToRgb(edge) ", Mitte " MvsdDiag.ToRgb(mid))
            MvsdScreen.Free(snap)
        }
        out.Push("")
        out.Push("1) ROUND/WON-Vorlage (nur enger Bannerkasten, kein Gruen-Fallback)")
        out.Push("   ROI relativ: x=" Round(EmoteDetect.BannerLeft * 100) "% y=" Round(EmoteDetect.BannerTop * 100)
            . "% w=" Round(EmoteDetect.BannerWidth * 100) "% h=" Round(EmoteDetect.BannerHeight * 100) "%")
        found := EmoteDetect.Scan(rect)
        out.Push("   Ergebnis: " (found ? "BANNER ERKANNT" : "nicht erkannt")
            . "  (" EmoteDetect.LastWhere ")")
        out.Push("   32x16-Raster: " (EmoteDetect.LastMatch >= 0 ? EmoteDetect.LastMatch "% Treffer von 512 Zellen; Schwellwert " EmoteDetect.BannerThreshold "%" : "keine gespeicherte Vorlage"))
        out.Push("")
        out.Push("1b) Bewegung im Bild (Emote-Rad-Erkennung)")
        base := EmoteDetect.Sample(rect)
        if base {
            Sleep(400)
            out.Push("   Aenderung nach 400 ms: " EmoteDetect.ChangedPct(rect, base) "% (nur Diagnose; KEIN Ausloeser)")
        } else {
            out.Push("   Messung nicht moeglich")
        }
        out.Push("")
        out.Push("2) Emote-Panel: Panel-Farbpunkte werden NICHT als Rad-Nachweis genutzt.")
        out.Push("   Der Ablauf klickt ausschliesslich bei Rad-Signatur >= " EmoteDetect.WheelThreshold "%.")
        out.Push("")
        out.Push("3) Emote-Panel (nur Zusatzmessung, kein Ausloeser)")
        box := EmoteDetect.PanelBBox(rect)
        if box
            out.Push("   erkannt: " box.MinX "," box.MinY " bis " box.MaxX "," box.MaxY " (" box.Hits " Treffer)")
        else
            out.Push("   nicht erkannt")
        return out
    }

    ; Zeichenraster des Banner-Bereichs: G=gruen, D=dunkel, W=hell, .=sonst
    static Grid(rect) {
        band := EmoteDetect.BannerBand(rect)
        cols := 58
        rows := 22
        stepX := max(1, Round(band.W / cols))
        stepY := max(1, Round(band.H / rows))
        snap := MvsdScreen.Grab(band.X, band.Y, band.W, band.H)
        if !snap
            return ["   Aufnahme fehlgeschlagen"]
        lines := []
        row := 0
        while (row < rows) {
            text := ""
            col := 0
            while (col < cols) {
                text .= MvsdDiag.Symbol(MvsdScreen.Pixel(snap, col * stepX, row * stepY))
                col++
            }
            lines.Push("   " text "  y=" (row * stepY))
            row++
        }
        MvsdScreen.Free(snap)
        return lines
    }

    static Symbol(color) {
        if (color < 0)
            return "?"
        r := color & 0xFF
        g := (color >> 8) & 0xFF
        b := (color >> 16) & 0xFF
        ; "G" = flaechig farbig (Kandidat fuer das Banner), nicht nur "gruen":
        ; ein Banner kann je nach Karte auch andersfarbig sein.
        if (g > 60 && g > r + 20 && g > b + 15)
            return "G"
        if (r < 70 && g < 90 && b < 70)
            return "D"
        if (r > 190 && g > 190 && b > 190)
            return "W"
        return "."
    }

    ; Haeufigste Farben im Banner-Suchbereich.
    static TopColors(rect, limit) {
        band := EmoteDetect.BannerBand(rect)
        snap := MvsdScreen.Grab(band.X, band.Y, band.W, band.H)
        if !snap
            return ["Aufnahme fehlgeschlagen"]
        step := max(4, Round(band.W / 120))
        counts := Map()
        y := 0
        while (y < snap.Height) {
            x := 0
            while (x < snap.Width) {
                color := MvsdScreen.Pixel(snap, x, y)
                if (color >= 0) {
                    key := MvsdDiag.Round8(color)
                    counts[key] := counts.Has(key) ? counts[key] + 1 : 1
                }
                x += step
            }
            y += step
        }
        MvsdScreen.Free(snap)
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
            result.Push(MvsdDiag.ToRgb(item[2]) "  " item[1] " Messpunkte")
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

    ; Schreibt den Bericht als Datei und in die Zwischenablage.
    static Save(hwnd, learnText := "") {
        text := ""
        try {
            for line in MvsdDiag.Report(hwnd, learnText)
                text .= line "`r`n"
        } catch as err {
            text .= "FEHLER in der Diagnose: " err.Message " (Zeile " err.Line ")`r`n"
        }
        path := A_Temp "\MVSD-Diagnose.txt"
        saved := false
        saveError := ""
        try {
            if FileExist(path)
                FileDelete(path)
            FileAppend(text, path, "UTF-8")
            saved := FileExist(path) && FileGetSize(path) > 0
            if !saved
                saveError := "Die Datei wurde nach dem Schreiben nicht gefunden oder ist leer."
        } catch as err {
            saveError := err.Message
        }
        try A_Clipboard := text
        return {Text: text, Path: path, Saved: saved, Error: saveError}
    }
}

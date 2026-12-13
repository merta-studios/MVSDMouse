#!/bin/bash
# Diagnose: findet heraus, an welcher Stelle der AutoHotkey-v2-Parser unter Wine
# haengen bleibt. Wird nur von Hand bzw. im Diagnose-Lauf benutzt.
set -u

WINE=${WINE:-wine}
AHK='C:\build\base\AutoHotkey64.exe'
B="$WINEPREFIX/drive_c/build"
D="$B/diag"
mkdir -p "$D"

validate() { # $1 = Windows-Pfad, $2 = Timeout
    timeout "${2:-20}" xvfb-run -a $WINE "$AHK" /validate "$1" >/tmp/v.log 2>&1
    return $?
}

echo "===== 1. Aussetzer-Test: dreimal dieselbe Datei ====="
for i in 1 2 3; do
    validate 'C:\build\Lib\Modus.ahk' 20
    echo "Modus  Lauf $i: rc=$?"
done
for i in 1 2 3; do
    validate 'C:\build\diag\v_ColorBgr.ahk' 20
    echo "ColorBgr Lauf $i: rc=$?"
done

echo "===== 2. Welche Funktion bringt den Haenger? ====="
python3 - "$B" <<'SPLIT'
import sys, re, pathlib
b = pathlib.Path(sys.argv[1])
lines = (b / "Lib" / "Design.ahk").read_text(encoding="utf-8").split("\n")
starts = [(i + 1, re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*\(", l).group(1))
          for i, l in enumerate(lines) if re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*\(", l)]
d = b / "diag"
for k in range(1, len(starts) + 1):
    end = starts[k][0] - 1 if k < len(starts) else len(lines)
    (d / ("part_%02d.ahk" % k)).write_text(
        "\n".join(lines[:end]) + "\n", encoding="utf-8")
print("Stufen:", len(starts))
SPLIT

for k in 01 02 03 04 05 06 07 08 09 10 11 12 13; do
    [ -f "$D/part_$k.ahk" ] || continue
    validate "C:\\build\\diag\\part_$k.ahk" 20
    rc=$?
    if [ $rc -eq 0 ]; then echo "Stufe $k: OK"
    else echo "Stufe $k: HAENGT (rc=$rc) $(grep -viE 'x connection|XIO:|fixme:|err:ole|wine: ' /tmp/v.log | head -3 | tr '\n' ' ')"; fi
done

echo "===== 3. Mikro-Tests: was genau bringt den Parser zum Stehen? ====="
mkdir -p "$D/micro"
write_micro() { printf '%s' "$2" > "$B/diag/micro/$1.ahk"; }

write_micro c1 '; a; b

F() {
    return 1
}
'
write_micro c2 '; a, b

F() {
    return 1
}
'
write_micro c3 '; Oberfläche – Änderung

F() {
    return 1
}
'
write_micro c4 'F() {
    return 1
}
'
write_micro c5 'F(a, b) {
    return Min(a,
        b)
}
'
write_micro c6 'F() {
    global App
    return App
}
'
write_micro c7 'F(x) {
    return Round(x * 2)
}
'
write_micro c8 'F() {
    y := "Pfad\MVSD"
    return y
}
'
write_micro c9 'F() {
    y := A_ScriptDir "\App.ico"
    return y
}
'

for m in "$B"/diag/micro/*.ahk; do
    nm=$(basename "$m")
    validate "C:\\build\\diag\\micro\\$nm" 20
    rc=$?
    echo "$nm rc=$rc $(grep -viE 'x connection|XIO:|fixme:|err:ole|wine: ' /tmp/v.log | head -2 | tr '\n' ' ')"
done

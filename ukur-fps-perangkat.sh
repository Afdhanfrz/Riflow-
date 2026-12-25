#!/usr/bin/env bash
# Ukur performa NYATA RizyFlow di perangkat (adb). Jalankan di APK lama dan baru dengan data yang sama.
# Pakai: ./ukur-fps-perangkat.sh [label] [paket]   (hasil di folder hasil_<label>/)
# Catatan: baris RZPERF (JS rAF & long task) hanya muncul di APK baru.
set -euo pipefail
LABEL="${1:-uji}"; PKG="${2:-app.rizyflow}"; OUT="hasil_$LABEL"; mkdir -p "$OUT"
W=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); X=${W%x*}; Y=${W#*x}
CX=$((X/2)); Y1=$((Y*75/100)); Y2=$((Y*25/100))
echo "== Mode layar =="; adb shell dumpsys display | grep -E "mActiveModeId|renderFrameRate" | head -4 || true
echo "Buka RizyFlow di tab Transaksi (>100 transaksi), lalu tekan Enter."; read -r _
adb logcat -c
adb shell am start -n "$PKG/.MainActivity" --es open perfon >/dev/null; sleep 1
adb shell dumpsys gfxinfo "$PKG" reset >/dev/null
( for _ in $(seq 10); do adb shell top -b -n 1 -H | grep -iE "rizyflow|RenderThread|Chrome_|sandboxed|GPU|%cpu" | head -14; echo ---; sleep 1; done ) > "$OUT/cpu.txt" &
CPU=$!
for _ in $(seq 8); do
  adb shell input swipe $CX $Y1 $CX $Y2 250; sleep 0.15
  adb shell input swipe $CX $Y2 $CX $Y1 250; sleep 0.15
done
echo "Sekarang pakai aplikasi manual 30 detik (pindah tab, geser kartu, buka modal/Transfer), lalu tekan Enter."; read -r _
wait $CPU || true
adb shell dumpsys gfxinfo "$PKG" framestats > "$OUT/gfxinfo.txt"
adb shell dumpsys meminfo "$PKG" > "$OUT/memori.txt"
adb shell am start -n "$PKG/.MainActivity" --es open perfoff >/dev/null; sleep 1
adb logcat -d | grep RZPERF > "$OUT/js.txt" || true
echo "== gfxinfo (proses aplikasi) =="
grep -E "Total frames|Janky frames|percentile|Missed Vsync|Slow UI|Slow issue|deadline missed" "$OUT/gfxinfo.txt" | head -20 || true
python3 - "$OUT/gfxinfo.txt" <<'PY'
import sys
head=None; dur=[]
for l in open(sys.argv[1]):
    r=l.strip().rstrip(',').split(',')
    if r[0]=='Flags': head={k:i for i,k in enumerate(r)}; continue
    if head and r[0]=='0':   # hanya frame normal
        try:
            a=int(r[head['IntendedVsync']]); b=int(r[head['FrameCompleted']])
            if b>a>0: dur.append((b-a)/1e6)
        except (ValueError,IndexError,KeyError): pass
if not dur: sys.exit("framestats kosong")
dur.sort(); n=len(dur)
print(f"{n} frame terakhir: p50={dur[n//2]:.2f} p95={dur[int(n*.95)]:.2f} p99={dur[min(n-1,int(n*.99))]:.2f} ms")
print(f"Selesai lebih dari 6,94 ms sejak vsync: {100*sum(x>6.94 for x in dur)/n:.1f}%  (durasi pipeline, bukan otomatis dropped frame)")
PY
echo "== JS & long task =="; cat "$OUT/js.txt"
echo "== Memori =="; grep -E "TOTAL PSS|TOTAL:|Graphics|GL mtrack" "$OUT/memori.txt" || true
echo "CPU: $OUT/cpu.txt. Beban GPU Mali butuh Perfetto / profiler; tidak terbaca lewat skrip ini."

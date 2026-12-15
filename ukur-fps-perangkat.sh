#!/usr/bin/env bash
# Ukur FPS / jank NYATA di perangkat Android via adb (tanpa mengubah APK).
# Jalankan di APK lama (sebelum) dan APK baru (sesudah) dengan perangkat & skenario yang sama.
# Prasyarat: adb terpasang, USB debugging aktif, RizyFlow sedang terbuka di layar.
# Pakai:  ./ukur-fps-perangkat.sh [label] [paket]
set -euo pipefail
LABEL="${1:-uji}"; PKG="${2:-app.rizyflow}"
W=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); X=${W%x*}; Y=${W#*x}
CX=$((X/2)); Y1=$((Y*75/100)); Y2=$((Y*25/100))

echo "== Mode layar aktif (refresh rate) =="
adb shell dumpsys display | grep -E "mActiveModeId|activeMode|DisplayModeRecord|renderFrameRate" | head -6 || true
echo
echo "Buka tab 'Transaksi' di RizyFlow lalu tekan Enter (disarankan >100 transaksi)."; read -r _
adb shell dumpsys gfxinfo "$PKG" reset >/dev/null
for i in 1 2 3 4 5 6 7 8; do
  adb shell input swipe $CX $Y1 $CX $Y2 250; sleep 0.15
  adb shell input swipe $CX $Y2 $CX $Y1 250; sleep 0.15
done
sleep 1
adb shell dumpsys gfxinfo "$PKG" framestats > "fps_${LABEL}.txt"
echo "== Ringkasan gfxinfo ($LABEL) =="
grep -E "Total frames rendered|Janky frames|50th percentile|90th percentile|95th percentile|99th percentile|Number (Missed Vsync|High input latency|Slow UI thread|Slow bitmap uploads|Slow issue draw commands|Frame deadline missed)" "fps_${LABEL}.txt" | head -14
python3 - "fps_${LABEL}.txt" <<'PY'
import sys,statistics as st
rows=[l.strip().split(',') for l in open(sys.argv[1]) if l[:2] in ('0,','1,') ]
iv=[];dur=[]
for r in rows:
    try:
        v=int(r[1]); done=int(r[13]); 
        if v<=0 or done<=v: continue
        iv.append(v); dur.append((done-v)/1e6)
    except: pass
if len(iv)<3: print("data framestats tidak cukup"); sys.exit()
d=[(b-a)/1e6 for a,b in zip(iv,iv[1:]) if 0<(b-a)/1e6<40]
print(f"frames={len(iv)}  selang antar-frame median={st.median(d):.2f} ms  => ritme tampil ~{1000/st.median(d):.0f} Hz")
dur.sort(); n=len(dur)
for lim,name in ((8.33,'120Hz'),(11.11,'90Hz'),(16.67,'60Hz')):
    print(f"  frame melewati budget {name} ({lim} ms): {100*sum(x>lim for x in dur)/n:.1f}%")
print(f"  durasi frame p50={dur[n//2]:.2f} p95={dur[int(n*.95)]:.2f} p99={dur[int(n*.99)-1]:.2f} ms")
PY
echo "Berkas mentah: fps_${LABEL}.txt"

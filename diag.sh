#!/bin/bash
# diag.sh: диагностика джиттера в играх (Fedora KDE, amdgpu)
# Запуск:  sudo nice -n 10 bash diag.sh [имя_процесса_игры]   (имя необязательно, ищется само)
# Enter в любой момент = пометка «ГЛЮК СЕЙЧАС» + подробный снимок. Ctrl+C = стоп.
[ "$EUID" -ne 0 ] && { echo "Запусти через sudo"; exit 1; }
export LC_ALL=C
GNAME="$1"
U=${SUDO_USER:-root}; H=$(getent passwd "$U" | cut -d: -f6)
D="$H/diag/$(date +%F_%H%M%S)"; mkdir -p "$D"
FAST="$D/fast.log"; HEAVY="$D/heavy.log"; INFO="$D/info.txt"
CARD=""; for c in /sys/class/drm/card*/device; do [ -e "$c/gpu_busy_percent" ] && CARD=$c; done
DRI=""; for d in /sys/kernel/debug/dri/*; do [ -e "$d/amdgpu_pm_info" ] && DRI=$d; done
[ -z "$CARD" ] && { echo "Не найден amdgpu (gpu_busy_percent). Проверь: ls /sys/class/drm/card*/device/gpu_busy_percent"; exit 1; }
TCK=$(getconf CLK_TCK)
HOGS="xray sing-box happd plasmashell kwin_wayland Xwayland firefox steamwebhelper"
VMK="pswpin pswpout pgmajfault allocstall_normal pgscan_kswapd pgscan_direct compact_stall workingset_refault_file workingset_refault_anon thp_split_page pgmigrate_success"
declare -A PT PV

irq(){ awk -v k="$1:" '$1==k{s=0;for(i=2;i<=NF&&$i~/^[0-9]+$/;i++)s+=$i;print s}' /proc/interrupts; }
vm(){ awk -v k="$1" '$1==k{print $2}' /proc/vmstat; }
mi(){ awk -v k="$1:" '$1==k{print int($2/1024)}' /proc/meminfo; }
psi(){ awk -v t="$2" '$1==t{for(i=2;i<=NF;i++) if($i~/^avg10=/){sub("avg10=","",$i);print $i}}' /proc/pressure/$1; }
ticks(){ local n=$1 s=0 p t; for p in $(pgrep -x "$n" 2>/dev/null); do
  t=$(sed 's/.*) //' /proc/$p/stat 2>/dev/null | awk '{print $12+$13}'); s=$((s+${t:-0})); done; echo $s; }
vmdelta(){ local k v d out=""; for k in $VMK; do v=$(vm $k); [ -z "$v" ] && continue
  d=$((v-${PV[$k]:-$v})); PV[$k]=$v; [ $d -ne 0 ] && out+="$k=+$d "; done; echo "${out:-none}"; }
gamepid(){
  if [ -n "$GNAME" ]; then pgrep -x "$GNAME" | head -1; return; fi
  local p c r best=0 bp=""
  for p in $(pgrep -f 'steamapps.common' 2>/dev/null); do
    c=$(cat /proc/$p/comm 2>/dev/null)
    case "$c" in steam*|pressure*|pv-*|bwrap|srt-*|reaper|python*|sh|bash|wineserver|services.exe|winedevice*|explorer.exe|plugplay*|svchost*|rpcss*|tabtip*) continue;; esac
    r=$(awk '/VmRSS/{print $2}' /proc/$p/status 2>/dev/null); r=${r:-0}
    [ "$r" -gt "$best" ] && { best=$r; bp=$p; }
  done; echo "$bp"; }

gfx_ns(){ local p=$1; [ -z "$p" ] && { echo 0; return; }
  grep -H -E '^(drm-client-id|drm-engine-gfx):' /proc/$p/fdinfo/* 2>/dev/null \
  | sed -E 's#^/proc/[0-9]+/fdinfo/([0-9]+):([a-z-]+):[ \t]+([0-9]+).*#\1 \2 \3#' \
  | awk '$2=="drm-client-id"{c[$1]=$3} $2=="drm-engine-gfx"{g[$1]=$3} END{for(f in g){id=c[f]; if(!(id in s)){s[id]=1; t+=g[f]}} print t+0}'; }
gpu_all(){ grep -H -E '^(drm-client-id|drm-engine-gfx):' /proc/[0-9]*/fdinfo/* 2>/dev/null \
  | sed -E 's#^/proc/([0-9]+)/fdinfo/([0-9]+):([a-z-]+):[ \t]+([0-9]+).*#\1 \2 \3 \4#' \
  | awk '$3=="drm-client-id"{c[$1" "$2]=$4} $3=="drm-engine-gfx"{g[$1" "$2]=$4} END{for(k in g){split(k,a," "); key=a[1] " " c[k]; if(!(key in seen)){seen[key]=1; s[a[1]]+=g[k]}} for(p in s) print p, s[p]}'; }

# ---------- info.txt ----------
gp0=$(gamepid)
{
 echo "== $(date)"; uname -r; cat /proc/cmdline
 echo "== clocksource: $(cat /sys/devices/system/clocksource/clocksource0/current_clocksource)"
 echo "== sysctl"; sysctl vm.swappiness vm.page-cluster
 echo "== swap"; swapon --show; zramctl
 echo "== versions"; rpm -q kwin plasma-workspace mesa-vulkan-drivers linux-firmware 2>&1
 echo "== steam flatpak"; flatpak info com.valvesoftware.Steam 2>/dev/null | grep -E 'Version|Branch|Commit'
 if [ -n "$gp0" ]; then
  echo "== game pid=$gp0 comm=$(cat /proc/$gp0/comm)"; tr '\0' ' ' </proc/$gp0/cmdline | cut -c1-300; echo
  echo "-- env"; tr '\0' '\n' </proc/$gp0/environ | grep -E '^(LD_PRELOAD|SteamGameId|PROTON_|DXVK_|VKD3D_|MESA_|RADV_|WINE|ENABLE_|STEAM_)'
  echo "-- libs"; grep -iE 'recorder|gameoverlay|gamemode|mangohud|gamescope' /proc/$gp0/maps | awk '{print $6}' | sort -u | head -20
 else echo "== игра не найдена (запусти скрипт после запуска игры)"; fi
 echo "== happ"; ps -o pid,etimes,pcpu,rss,args -C xray,sing-box 2>/dev/null | cut -c1-160
} > "$INFO" 2>&1
chown -R "$U" "$D" 2>/dev/null

# ---------- подробный снимок ----------
heavy(){
 local why="$1" ts gp since pids n
 ts=$(date +%T); gp=$(gamepid); since=$(date -d '-120 sec' '+%F %T')
 echo "   [подробный снимок $ts: $why ...]"
 {
 echo "################ $ts  [$why] ################"
 echo "-- clocksource: $(cat /sys/devices/system/clocksource/clocksource0/current_clocksource)"
 dmesg -T 2>/dev/null | grep -iE 'clocksource|tsc|watchdog' | tail -5
 echo "-- температуры/питание"; sensors 2>/dev/null | grep -E 'Tctl|Tdie|edge|PPT'
 echo "-- частота CPU МГц (мин/средн/макс)"
 cat /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq 2>/dev/null | awk '{v=$1/1000;s+=v;n++;if(min==""||v<min)min=v;if(v>max)max=v}END{if(n)printf "%d / %d / %d\n",min,s/n,max}'
 echo "-- процессы по CPU (мгновенно, 2 с)"
 pidstat -u 2 1 2>/dev/null | awk '$1=="Average:" && $2 ~ /^[0-9]+$/' | sort -k8 -nr | head -10 | awk '{printf "  cpu=%s%% wait=%s%% pid=%s %s\n",$8,$7,$3,$9}'
 if [ -n "$gp" ]; then
  echo "-- игра pid=$gp $(cat /proc/$gp/comm) работает $(ps -o etimes= -p $gp | tr -d ' ') с"
  echo "-- потоки игры за 3 с (tid %usr %sys %wait %cpu имя)"
  pidstat -u -t -p $gp 3 1 2>/dev/null | awk '$1=="Average:" && $3=="-"' | sort -k9 -nr | head -14 | awk '{printf "  %s %s %s %s %s %s %s %s\n",$4,$5,$6,$8,$9,$11,$12,$13}'
  echo "-- состояния потоков игры (число состояние ожидание-в-ядре)"
  for t in /proc/$gp/task/*; do echo "$(awk '/^State/{print $2}' $t/status 2>/dev/null) $(cat $t/wchan 2>/dev/null)"; done | sort | uniq -c | sort -nr | head -10
  echo "-- переключения контекста игры: $(grep -E 'ctxt' /proc/$gp/status | tr -s ' \t\n' ' ')"
 else echo "-- игра не найдена"; fi
 echo "-- оболочка / KWin / прокси по потокам (2 с)"
 pids=$(pgrep -d, -x 'kwin_wayland|plasmashell|xray|sing-box|Xwayland' 2>/dev/null)
 [ -n "$pids" ] && pidstat -u -t -p $pids 2 1 2>/dev/null | awk '$1=="Average:" && $3=="-" && $9+0>3' | sort -k9 -nr | head -8 | awk '{printf "  cpu=%s%% %s %s\n",$9,$11,$12}'
 echo "-- КТО ГРУЗИТ GPU (gfx-движок, % за 2 с, по данным fdinfo)"
 gpu_all | sort > /tmp/.g1; sleep 2; gpu_all | sort > /tmp/.g2
 join -j1 /tmp/.g1 /tmp/.g2 | awk '{printf "%d %.0f\n",$1,($3-$2)/2e9*100}' | sort -k2 -nr | head -8 | while read gpid gpct; do echo "  ${gpct}%  $(cat /proc/$gpid/comm 2>/dev/null) pid=$gpid"; done
 echo "-- GPU"
 echo "busy=$(cat $CARD/gpu_busy_percent) vram=$(( $(cat $CARD/mem_info_vram_used)/1048576 ))M gtt=$(( $(cat $CARD/mem_info_gtt_used)/1048576 ))M"
 awk '/\*/' $CARD/pp_dpm_sclk $CARD/pp_dpm_mclk $CARD/pp_dpm_fclk 2>/dev/null
 [ -n "$DRI" ] && grep -E 'GPU Load|SCLK|MCLK|Power|Temperature' $DRI/amdgpu_pm_info 2>/dev/null | head -12
 [ -n "$DRI" ] && { echo "-- fence (отправлено/сигнал)"; head -40 $DRI/amdgpu_fence_info 2>/dev/null; }
 echo "-- память МБ"; free -m | sed -n '1,3p'
 echo "-- zram (исходные сжатые занято, МБ): $(awk '{printf "%d %d %d",$1/1048576,$2/1048576,$3/1048576}' /sys/block/zram0/mm_stat 2>/dev/null)"
 echo "-- vmstat за период: $(vmdelta)"
 echo "-- давление"; for f in cpu memory io; do echo "$f: $(head -1 /proc/pressure/$f)"; done
 echo "-- журнал warning+ за 120 с"
 journalctl --since "$since" -p warning --no-pager -o short-precise 2>/dev/null | grep -vE 'pressure-vessel|bwrap' | cut -c1-220 | tail -25
 echo "-- журнал: kwin/portal/flatpak/gamemode/oom/amdgpu за 120 с"
 journalctl --since "$since" --no-pager -o short-precise 2>/dev/null | grep -iE 'kwin|PlasmaQuick|portal|flatpak|packagekit|gamemode|oom|amdgpu|drm' | cut -c1-220 | tail -25
 echo
 } >> "$HEAVY" 2>&1
}

# ---------- быстрый цикл ----------
read_sys(){ c_tlb=$(irq TLB); c_ctx=$(awk '/^ctxt/{print $2}' /proc/stat)
 read c_cb c_ct < <(awk '/^cpu /{print $2+$3+$4+$7+$8, $2+$3+$4+$5+$6+$7+$8}' /proc/stat); c_so=$(vm pswpout); }
read_game(){ gp=$(gamepid); g_cpu=0; g_wait=0; g_frm=0; age=-; g_gfx=0; k_gfx=0; kp=$(pgrep -x kwin_wayland | head -1); k_gfx=$(gfx_ns $kp)
 [ -z "$gp" ] && return
 g_gfx=$(gfx_ns $gp)
 read g_cpu g_wait < <(cat /proc/$gp/task/*/schedstat 2>/dev/null | awk '{c+=$1;w+=$2}END{print c+0,w+0}')
 local t c v; for t in /proc/$gp/task/*; do c=$(cat $t/comm 2>/dev/null)
  case "$c" in dxvk-frame*|WSI*) v=$(cut -d' ' -f1 $t/schedstat 2>/dev/null); g_frm=$((g_frm+${v:-0}));; esac; done
 age=$(ps -o etimes= -p $gp 2>/dev/null | tr -d ' ')s; }
fast(){
 local NOW dtn ts hg n cur d pct gc gw gf cb ct
 NOW=$(date +%s%N); ts=$(date +%T); dtn=$((NOW-PNOW)); [ $dtn -le 0 ] && dtn=1
 read_sys; read_game
 cb=$((c_cb-p_cb)); ct=$((c_ct-p_ct)); [ $ct -le 0 ] && ct=1
 if [ -n "$gp" ] && [ "$gp" = "$pgp" ]; then
   gc=$(( (g_cpu-p_gcpu)*100/dtn )); gw=$(( (g_wait-p_gwait)*100/dtn )); gf=$(( (g_frm-p_gfrm)*100/dtn )); gg=$(( (g_gfx-p_ggfx)*100/dtn ))
 else gc=0; gw=0; gf=0; gg=0; fi
 kg=$(( (k_gfx-p_kgfx)*100/dtn )); [ $kg -lt 0 ] && kg=0
 hg=""; for n in $HOGS; do cur=$(ticks $n); d=$((cur-${PT[$n]:-$cur})); PT[$n]=$cur
   pct=$(( d*100*1000000000/TCK/dtn )); [ $pct -ge 5 ] && hg+="$n=${pct}% "; done
 echo "$ts game=$(cat /proc/$gp/comm 2>/dev/null) age=${age} game_gpu=${gg}% kwin_gpu=${kg}% game_cpu=${gc}% game_runq_wait=${gw}% frame_thr=${gf}% | sys_cpu=$((100*cb/ct))% load=$(cut -d' ' -f1 /proc/loadavg) psi_cpu=$(psi cpu some) psi_mem=$(psi memory some) | busy=$(cat $CARD/gpu_busy_percent) sclk=$(awk '/\*/{print $2}' $CARD/pp_dpm_sclk) vram=$(( $(cat $CARD/mem_info_vram_used)/1048576 ))M gtt=$(( $(cat $CARD/mem_info_gtt_used)/1048576 ))M avail=$(mi MemAvailable)M swap=$(( $(mi SwapTotal)-$(mi SwapFree) ))M so/s=$(( (c_so-p_so)*1000000000/dtn )) | tlb/s=$(( (c_tlb-p_tlb)*1000000000/dtn )) ctx/s=$(( (c_ctx-p_ctx)*1000000000/dtn )) | clk=$(cat /sys/devices/system/clocksource/clocksource0/current_clocksource) | ${hg:-тихо}" | tee -a "$FAST"
 PNOW=$NOW; p_tlb=$c_tlb; p_ctx=$c_ctx; p_cb=$c_cb; p_ct=$c_ct; p_so=$c_so; p_gcpu=$g_cpu; p_gwait=$g_wait; p_gfrm=$g_frm; p_ggfx=$g_gfx; p_kgfx=$k_gfx; pgp=$gp
}

echo "Логи: $D"
echo "Enter = пометка «ГЛЮК СЕЙЧАС» + подробный снимок. Подробный снимок сам раз в 5 минут. Ctrl+C = стоп."
vmdelta >/dev/null; PNOW=$(date +%s%N); read_sys; read_game
p_tlb=$c_tlb; p_ctx=$c_ctx; p_cb=$c_cb; p_ct=$c_ct; p_so=$c_so; p_gcpu=$g_cpu; p_gwait=$g_wait; p_gfrm=$g_frm; p_ggfx=$g_gfx; p_kgfx=$k_gfx; pgp=$gp
for n in $HOGS; do PT[$n]=$(ticks $n); done
heavy "СТАРТ (база для сравнения)"
tick=0
while :; do
 read -t 5 -n1 _ 2>/dev/null </dev/tty; rc=$?
 if [ $rc -eq 0 ]; then echo "$(date +%T) >>>>>>>> ГЛЮК СЕЙЧАС (метка) <<<<<<<<" | tee -a "$FAST"; heavy "ГЛЮК СЕЙЧАС (метка)"
 elif [ $rc -le 128 ]; then sleep 5; fi
 fast; tick=$((tick+1))
 [ $((tick % 60)) -eq 0 ] && heavy "авто, раз в 5 минут"
done

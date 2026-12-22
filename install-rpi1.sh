#!/usr/bin/env bash
# Steren COM-8230+ (AIC8800D80 MCU1) on Raspberry Pi 1 B+.
# Wrapper for shenmintao/aic8800d80, branch legacy-mcu1.
set -Eeuo pipefail

log() { printf '[rpi1] %s\n' "$*"; }
warn() { printf '[rpi1] AVISO: %s\n' "$*" >&2; }
die() { printf '[rpi1] ERROR: %s\n' "$*" >&2; exit 1; }

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$SCRIPT_DIR"
[[ $EUID -eq 0 ]] || die 'Ejecuta con sudo: sudo bash ./install-rpi1.sh'
[[ -f install.sh && -f dkms.conf && -f drivers/aic8800/Makefile ]] || die 'Coloca este script en la raiz del repositorio aic8800d80.'
command -v git >/dev/null || die 'Falta git.'
branch="$(git -C "$SCRIPT_DIR" branch --show-current 2>/dev/null || true)"
[[ "$branch" == legacy-mcu1 ]] || die "Rama actual: ${branch:-desconocida}. Usa git clone -b legacy-mcu1 https://github.com/shenmintao/aic8800d80.git"
arch="$(uname -m)"
[[ "$arch" == armv6l ]] || die "Arquitectura $arch no validada; este instalador es para ARMv6."
model="$(tr -d '\0' </proc/device-tree/model 2>/dev/null || true)"
[[ "$model" == *'Raspberry Pi Model B Plus'* || "$model" == *'Raspberry Pi Model B+'* ]] || warn "Modelo no confirmado como Pi 1 B+: ${model:-desconocido}."
kr="$(uname -r)"
[[ -d "/lib/modules/$kr/build" ]] || die "Faltan headers del kernel $kr: /lib/modules/$kr/build"
command -v dkms >/dev/null || warn 'DKMS no encontrado: el instalador original intentara instalar dependencias.'
command -v iw >/dev/null || warn 'Falta iw: la verificacion de asociacion sera limitada.'
# Avoid a silent mismatch between loader and WLAN module.
grep -Eq '^export CONFIG_PREALLOC_RX_SKB[[:space:]]*=[[:space:]]*y' drivers/aic8800/Makefile || die 'CONFIG_PREALLOC_RX_SKB debe ser y en el Makefile principal.'
grep -Eq '^export CONFIG_PREALLOC_TXQ[[:space:]]*=[[:space:]]*y' drivers/aic8800/Makefile || die 'CONFIG_PREALLOC_TXQ debe ser y en el Makefile principal.'

log "Modelo: ${model:-no identificado}; kernel: $kr; rama: $branch"
log 'El instalador original puede reemplazar DKMS, firmware y reglas udev.'
log 'Conserva Ethernet/SSH y acceso fisico; una carga defectuosa puede bloquear la Raspberry.'
# A temporary diagnostic blacklist from previous troubleshooting prevents autoload.
blockfile=/etc/modprobe.d/aic8800-test.conf
if [[ -f "$blockfile" ]]; then
    warn "Existe $blockfile; se preservara, no se eliminara automaticamente."
fi

# Use original installer for dependencies, preflight, firmware, DKMS, udev and modeswitch.
# Limit make concurrency for 512 MB RAM; original Makefiles may invoke make recursively.
export MAKEFLAGS='-j1'
log 'Ejecutando instalador original...'
bash "$SCRIPT_DIR/install.sh" || die 'Fallo install.sh; revisa su log. No reinicies hasta diagnosticar.'

log 'Comprobando modulos instalados...'
for module in aic_load_fw aic8800_fdrv; do
    path="$(modinfo -n "$module" 2>/dev/null || true)"
    [[ -n "$path" && -f "$path" ]] || die "No se encontro el modulo $module instalado."
    vm="$(modinfo -F vermagic "$module" | awk '{print $1}')"
    [[ "$vm" == "$kr" ]] || die "$module tiene vermagic $vm, se esperaba $kr."
    log "$module: $path"
done
modinfo -F alias aic_load_fw | grep -qi 'vA69Cp8D80' || die 'Falta alias USB a69c:8d80 en aic_load_fw.'
modinfo -F alias aic8800_fdrv | grep -qi 'vA69Cp8D81' || die 'Falta alias USB a69c:8d81 en aic8800_fdrv.'
# Exported symbols should be visible in the loader's module symbol table.
if command -v nm >/dev/null; then
    tmp="$(mktemp /tmp/aic-load-fw.XXXXXX.ko)"
    trap 'rm -f "$tmp"' EXIT
    loader="$(modinfo -n aic_load_fw)"
    case "$loader" in
        *.xz) xzcat "$loader" > "$tmp" ;;
        *.zst) zstd -dc "$loader" > "$tmp" ;;
        *) cp "$loader" "$tmp" ;;
    esac
    for sym in aicwf_rxbuff_size_get aicwf_prealloc_rxbuff_alloc aicwf_prealloc_rxbuff_free; do
        nm "$tmp" | grep -Eq " [Tt] ${sym}$" || die "Falta simbolo $sym en aic_load_fw."
    done
    log 'Simbolos RX verificados.'
fi

# If the original installer's load happened before mode switching, allow time.
log 'Esperando interfaz WLAN (hasta 60 segundos)...'
found=''
for ((i=0; i<30; i++)); do
    for iface in /sys/class/net/wlan*; do
        [[ -e "$iface" ]] || continue
        found="${iface##*/}"
        break
    done
    [[ -n "$found" ]] && break
    sleep 2
done
if [[ -z "$found" ]]; then
    warn 'No aparecio wlan*. Comprueba lsusb, reglas udev, blacklist y dmesg.'
    warn 'Si existe a69c:5723, revisa el cambio de modo; si a69c:8d81, revisa aic8800_fdrv.'
    warn 'No se considera verificada la conectividad Wi-Fi.'
    exit 2
fi
log "Interfaz encontrada: $found"
if command -v iw >/dev/null; then
    iw dev "$found" link || true
fi
if ip -4 addr show dev "$found" | grep -q 'inet '; then
    log "Direccion IPv4: $(ip -4 -o addr show dev "$found" | awk '{print $4}' | head -n1)"
else
    warn 'WLAN existe, pero no tiene IPv4. Configura la red con tu gestor de conexiones.'
fi
log 'Instalacion completada; comprueba tambien tras reiniciar con Ethernet conectado.'
if [[ -f "$blockfile" ]]; then
    warn "ATENCION: $blockfile sigue activo y puede impedir la carga automatica tras reiniciar."
    warn 'Tras verificar el estado, mueve esa regla fuera de /etc/modprobe.d y reinicia en una prueba controlada.'
fi

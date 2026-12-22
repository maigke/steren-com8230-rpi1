# Instalación del Steren COM-8230+ AX900 en Raspberry Pi 1 B+

Guía del instalador auxiliar `install-rpi1.sh`, basado en el repositorio [shenmintao/aic8800d80](https://github.com/shenmintao/aic8800d80), rama **`legacy-mcu1`**.

> **Estado:** procedimiento basado en una Raspberry Pi 1 B+ con kernel `6.18.65+rpt-rpi-v6` y adaptador Steren COM-8230+ V0.1 (AIC8800D80 MCU1). El adaptador **sí funcionó** manualmente con `wlan0` y conectividad IP. El instalador auxiliar tiene sintaxis Bash verificada, pero **no se ha validado de extremo a extremo en una instalación limpia**.

## Hardware y requisitos

- Raspberry Pi 1 B+ (ARMv6, `armv6l`) con Raspberry Pi OS y acceso a Internet por **Ethernet**.
- Adaptador Steren COM-8230+ AX900; identificadores observados: `a69c:5723` (almacenamiento), `a69c:8d80` (antes de firmware) y `a69c:8d81` (tras firmware).
- Encabezados del kernel activo en `/lib/modules/$(uname -r)/build`.
- Acceso físico a la Raspberry: un fallo del controlador puede interrumpir SSH y Ethernet.
- Utilidades `git`, `dkms`, `make`, compilador C, `usb-modeswitch`, `eject`, `iw` y `ip`. El instalador original intenta instalar dependencias.

## Instalación nueva

Descarga la rama correcta y copia **`install-rpi1.sh`** en la raíz del repositorio, junto a `install.sh` y `dkms.conf`:

```bash
git clone -b legacy-mcu1 https://github.com/shenmintao/aic8800d80.git
cd aic8800d80
# Copia aquí el archivo descargado install-rpi1.sh
chmod +x install-rpi1.sh
sudo ./install-rpi1.sh
```

**Precaución:** el script llama al `install.sh` original, que puede sustituir módulos DKMS, firmware y reglas udev. Haz una copia de seguridad antes de ejecutarlo sobre un sistema que ya funciona. No desconectes Ethernet durante la instalación.

## Qué verifica el script

1. Ejecución como `root`, directorio del repositorio, rama `legacy-mcu1` y arquitectura `armv6l`.
2. Presencia de encabezados para el kernel en uso.
3. En `drivers/aic8800/Makefile`, `CONFIG_PREALLOC_RX_SKB=y` y `CONFIG_PREALLOC_TXQ=y`.
4. Ejecuta el instalador original con compilación limitada a un trabajo (`MAKEFLAGS=-j1`).
5. Confirma que `aic_load_fw` y `aic8800_fdrv` están instalados, con `vermagic` del kernel activo y alias USB para `8d80` y `8d81`.
6. Comprueba que `aic_load_fw` define los símbolos `aicwf_rxbuff_size_get`, `aicwf_prealloc_rxbuff_alloc` y `aicwf_prealloc_rxbuff_free`.
7. Espera hasta 60 segundos por una interfaz cuyo nombre empiece por `wlan`; si aparece, muestra su enlace y su dirección IPv4 si existe.

**Importante:** encontrar `wlan0` no garantiza Internet. El script no configura contraseñas Wi-Fi ni prueba `ping`; puede terminar sin IPv4, con una advertencia. Tampoco elimina automáticamente `/etc/modprobe.d/aic8800-test.conf` si existe.

## Salida ilustrativa (NO es una ejecución real)

El instalador original imprime mensajes adicionales de instalación y DKMS. La sección siguiente representa solo los mensajes principales del auxiliar cuando todo funciona:

```text
[rpi1] Modelo: Raspberry Pi Model B Plus Rev 1.2; kernel: 6.18.65+rpt-rpi-v6; rama: legacy-mcu1
[rpi1] El instalador original puede reemplazar DKMS, firmware y reglas udev.
[rpi1] Conserva Ethernet/SSH y acceso fisico; una carga defectuosa puede bloquear la Raspberry.
[rpi1] Ejecutando instalador original...
... salida de install.sh ...
[rpi1] Comprobando modulos instalados...
[rpi1] aic_load_fw: /lib/modules/6.18.65+rpt-rpi-v6/updates/dkms/aic_load_fw.ko.xz
[rpi1] aic8800_fdrv: /lib/modules/6.18.65+rpt-rpi-v6/updates/dkms/aic8800_fdrv.ko.xz
[rpi1] Simbolos RX verificados.
[rpi1] Esperando interfaz WLAN (hasta 60 segundos)...
[rpi1] Interfaz encontrada: wlan0
Connected to ...
[rpi1] Direccion IPv4: 192.168.1.80/24
[rpi1] Instalacion completada; comprueba tambien tras reiniciar con Ethernet conectado.
```

La IP `192.168.1.80/24` procede de la prueba anterior y **no es una IP garantizada** para instalaciones nuevas.

## Verificación manual tras instalar y reiniciar

Mantén Ethernet conectado. Entra por SSH y ejecuta:

```bash
lsusb
lsmod | grep -E 'aic_load_fw|aic8800_fdrv'
iw dev
ip -4 addr show wlan0
iw dev wlan0 link
ping -I wlan0 -c 4 1.1.1.1
```

Resultado esperado: `a69c:8d81`, ambos módulos cargados, interfaz `wlan0`, IP local y respuestas al `ping` por Wi-Fi. Si la red no está configurada, la interfaz puede existir sin conexión.

## Solución de problemas

- **`Unknown symbol aicwf_*rxbuff*`:** se compiló `aic_load_fw` sin preasignación RX. Reconstruye **ambos módulos desde `drivers/aic8800/`**, con `CONFIG_PREALLOC_RX_SKB=y` y `CONFIG_PREALLOC_TXQ=y`; no compiles solo el subdirectorio con sus valores predeterminados.
- **Solo `a69c:5723`:** revisa las reglas `aic.rules`, `usb_modeswitch` y `eject` instaladas por el repositorio.
- **`a69c:8d80` pero no `8d81`:** revisa `aic_load_fw`, firmware y `sudo dmesg`.
- **`a69c:8d81` pero sin `wlan0`:** revisa `aic8800_fdrv`, alias USB y `sudo dmesg`.
- **Bloqueo de carga automática:** si existe `/etc/modprobe.d/aic8800-test.conf` con `blacklist`, revisa su contenido antes de moverlo fuera de `/etc/modprobe.d/`; conserva una copia de seguridad.
- **Advertencia DKMS sobre diferencias:** comprueba `dkms status`, `modinfo -n` y la procedencia de los módulos antes de forzar reinstalaciones.
- **Fallo USB o pérdida de SSH:** no repitas cargas de módulos; recupera el equipo físicamente y examina el registro del arranque anterior.

## Limitaciones

- Solo se ha probado el adaptador Steren COM-8230+ V0.1 sobre Raspberry Pi 1 B+ con el kernel citado.
- El controlador externo utiliza reglas regulatorias personalizadas; verifica el cumplimiento de la normativa aplicable antes del uso permanente.
- DKMS recompila al actualizar el kernel, pero eso **no garantiza** compatibilidad con kernels futuros.
- El instalador es una capa auxiliar, no una sustitución del instalador original ni una solución oficial del fabricante.

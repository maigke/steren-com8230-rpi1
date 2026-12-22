# Steren COM-8230+ AX900 en Raspberry Pi 1 B+

Instalador comunitario para utilizar el adaptador USB Wi-Fi 6 **Steren COM-8230+ V0.1** (AIC8800D80, MCU1) en **Raspberry Pi 1 B+ con Raspberry Pi OS Lite**.

> **No es un proyecto oficial de Steren ni de Shenmintao.** Es una capa de instalación y verificación que reutiliza el trabajo de [shenmintao/aic8800d80](https://github.com/shenmintao/aic8800d80), específicamente la rama [`legacy-mcu1`](https://github.com/shenmintao/aic8800d80/tree/legacy-mcu1).

## ¿Por qué existe este repositorio?

La [página del Steren COM-8230+](https://www.steren.com.mx/nano-adaptador-usb-wi-fi-6-ax900-2-4-ghz-y-5-ghz.html) anuncia compatibilidad con Linux. Sin embargo, **al momento de preparar este proyecto, el recurso de controlador encontrado por el autor en el espacio de descargas de Steren era un archivo `.exe`**. Ese instalador no es ejecutable de forma nativa en Raspberry Pi OS Lite y **el adaptador no funcionó *out of the box* en una Raspberry Pi 1 B+**.

Esta observación describe la experiencia con el modelo y sistema indicados; no implica que Steren no ofrezca otros recursos o que el adaptador sea incompatible con todas las distribuciones Linux.

## Hardware y entorno comprobados

- Raspberry Pi 1 Model B+ (ARMv6, `armv6l`, 512 MB).
- Raspberry Pi OS Lite, kernel probado: `6.18.65+rpt-rpi-v6`.
- Steren COM-8230+ V0.1, identificador impreso `IFT ELSTCO24-30591`.
- Identificadores USB observados: `a69c:5723` → `a69c:8d80` → `a69c:8d81`.
- Red inalámbrica creada: `wlan0`. En la prueba manual obtuvo IP y acceso a Internet.

**Estado de validación:** se confirmó el funcionamiento manual en ese equipo. **El instalador automatizado todavía no ha sido validado de extremo a extremo en una instalación limpia**. No se garantiza compatibilidad con otros kernels, revisiones del adaptador o modelos de Raspberry Pi.

## Instalación

Necesitas Ethernet funcional, acceso SSH o consola, acceso físico para recuperación y encabezados del kernel instalado.

```bash
git clone -b legacy-mcu1 https://github.com/shenmintao/aic8800d80.git
cd aic8800d80
# Copia install-rpi1.sh desde este repositorio a este directorio
chmod +x install-rpi1.sh
sudo ./install-rpi1.sh
```

El script comprueba la arquitectura ARMv6, la rama `legacy-mcu1`, los encabezados, las opciones `CONFIG_PREALLOC_RX_SKB=y` y `CONFIG_PREALLOC_TXQ=y`, ejecuta el instalador original, verifica los módulos DKMS y los símbolos RX, y espera hasta 60 segundos a que aparezca `wlan0`.

**Atención:** el script ejecuta `install.sh` del proyecto original, que puede cambiar firmware, módulos DKMS y reglas udev. Haz respaldo antes de usarlo en un sistema que ya funciona. Un error del kernel puede cortar también Ethernet/SSH en la Pi 1 B+.

Consulta [INSTALL_RPI1.md](INSTALL_RPI1.md) para requisitos, comprobaciones y recuperación.

## Verificar Wi-Fi

```bash
lsusb
lsmod | grep -E 'aic_load_fw|aic8800_fdrv'
iw dev
ip -4 addr show wlan0
iw dev wlan0 link
ping -I wlan0 -c 4 1.1.1.1
```

La existencia de `wlan0` no garantiza que ya tengas una red configurada. Mantén Ethernet hasta verificar conectividad tras reiniciar.

## Problema técnico resuelto

Al compilar `aic_load_fw` por separado, `aic8800_fdrv` no encontraba los símbolos:

- `aicwf_rxbuff_size_get`
- `aicwf_prealloc_rxbuff_alloc`
- `aicwf_prealloc_rxbuff_free`

La compilación conjunta desde `drivers/aic8800/`, con `CONFIG_PREALLOC_RX_SKB=y` y `CONFIG_PREALLOC_TXQ=y`, incorpora las funciones requeridas. El instalador auxiliar comprueba su presencia.

## Créditos y licencias

**Crédito principal:** [Shenmintao y colaboradores del repositorio aic8800d80](https://github.com/shenmintao/aic8800d80) por el controlador, firmware distribuido en el proyecto, reglas, soporte DKMS e instalador original. **Este repositorio no reclama autoría sobre esos componentes.**

Este repositorio distribuye únicamente scripts y documentación auxiliares, no una copia del controlador ni de los binarios de firmware. Los componentes descargados desde el repositorio original conservan sus respectivas licencias y avisos de copyright. Revisa el archivo [`LICENSE` del proyecto original](https://github.com/shenmintao/aic8800d80/blob/legacy-mcu1/LICENSE) antes de redistribuir su código.

**Steren** es la marca del adaptador comercial; su mención es únicamente para identificar el hardware. No existe afiliación ni respaldo oficial de Steren.

## Contribuciones

Se agradecen pruebas reproducibles en Raspberry Pi OS Lite y reportes con modelo de placa, `uname -r`, identificadores `lsusb` y registros `dmesg` (elimina contraseñas y datos personales).

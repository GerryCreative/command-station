# Gerry Command Station

Instalación estilo PhoneBox, controlada por Muse, segura y local.

## Cómo se instala (meta)
En PowerShell normal en la PC, con el cel viejo conectado por USB y depuración USB autorizada:
`irm https://raw.githubusercontent.com/GerryCreative/command-station/main/setup.ps1 | iex`

El instalador: descarga el agente, verifica SHA-256, instala ADB si falta,
instala la APK con `adb install -r`, hace `adb reverse tcp:8766 tcp:8766`,
arranca el agente local y abre ajustes en http://127.0.0.1:8766

## Cómo lo controla Muse
Muse NO entra directo a tu PC desde internet. Eso sería inseguro.
Control seguro en 3 vías:
1. Muse actualiza el diseño/widgets/config en el repo; el agente en tu PC jala cambios firmados/verificados.
2. Muse prepara scripts locales (como el de pedidos/filamento) que empujan datos al panel por webhook local.
3. Tú me pides un cambio aquí en el chat, yo lo dejo listo, el agente lo aplica en tu LAN. Acciones críticas siempre con tu confirmación en pantalla.

Comandos remotos: solo lista blanca en la PC. Nada de comandos arbitrarios.
Sin puertos públicos, sin acceso externo por defecto, PIN/QR para emparejar, clave única, log de auditoría local.

## Piezas
- `android/` APK WebView pantalla completa, animación, asistente por voz/texto, mantener pantalla encendida
- `agent/` agente Windows local: métricas, fotos, comandos pre-autorizados, alertas
- `index.html` interfaz premium animada
- `setup.ps1` instalador de una línea
- `control/` protocolo de control Muse <-> agente

Estado 11 dic 2026 (noche): agente local FUNCIONAL y probado (UI, /metrics.json,
/photos.json desde Pictures\PhoneBox, /control con PIN + lista blanca + confirmacion
en criticos + auditoria + freno anti fuerza bruta; probado: 401 sin PIN, 200 con PIN
en dry-run, 409 apagar sin confirmar, 403 comando arbitrario). UI conectada a datos
reales cada 3 s y porta retrato desde la carpeta. Proyecto Android completo
(manifest, gradle, red segura solo 127.0.0.1, reintento si el agente no arranca).
Instalador fail-closed: no instala nada hasta publicar hashes reales.
FALTA: compilar/firmar APK (Android SDK + JDK 17, no hay Java en el entorno de Muse),
publicar repo+Release en GitHub con SHA-256, pegar hashes en setup.ps1.
En la PC: `pip install psutil` para CPU/RAM/red reales; temperaturas via
LibreHardwareMonitor local (127.0.0.1:8085) si Gerry lo activa; FPS/RTSS pendiente.

# Instalar Command Station y desinstalar PhoneBox

## Orden seguro
No desinstales PhoneBox hasta que Command Station esté instalada y probada en el cel viejo.
Si lo quitas antes, te quedas sin panel.

## Instalar Command Station (cuando la APK esté compilada y publicada)
1. Cel viejo: Ajustes > Información del teléfono > toca 7 veces Número de compilación.
2. Ajustes > Opciones de desarrollador > activa Depuración USB.
3. Conecta el cel viejo a la PC con cable de datos y toca Permitir en el cel.
4. En la PC abre PowerShell normal, NO como administrador.
5. Pega la línea que te dé Muse, estilo PhoneBox:
   irm https://raw.githubusercontent.com/GerryCreative/command-station/main/setup.ps1 | iex
6. El instalador verifica SHA-256, instala ADB si falta, instala la APK por USB, arranca el agente local y abre ajustes en http://127.0.0.1:8766
7. Empareja con PIN, prueba: mi avatar en movimiento, tocarme para hablar, temperaturas/FPS, porta retrato, botones con confirmación.
8. Deja que arranque con Windows solo si te gusta cómo quedó.

## Desinstalar PhoneBox (después de probar lo nuestro)
### Cel viejo
Ajustes > Aplicaciones > PhoneBox > Desinstalar.

### PC Windows
1. Cierra PhoneBox desde la bandeja del sistema, junto al reloj.
2. Ajustes > Aplicaciones > Aplicaciones instaladas > PhoneBox / PhoneBox Agent > Desinstalar, si aparece.
3. Si no aparece, borra la carpeta %LOCALAPPDATA%\PhoneBox
4. Quita el arranque automático: Administrador de tareas > Inicio > PhoneBox > Deshabilitar.
5. Desactiva la tarea programada "PhoneBox Gerry Creative" de las 8 a.m., porque empujaba pedidos/filamento a PhoneBox. Command Station tendrá la suya.
6. Opcional: quita la regla de firewall de PhoneBox en Seguridad de Windows > Firewall > Permitir una aplicación.
7. Reinicia la PC y confirma que ya no abre 127.0.0.1:8765

Guarda tu carpeta C:\Users\GERRY\Desktop\phonebox por si quieres volver. No la borres el primer día.

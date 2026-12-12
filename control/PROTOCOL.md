# Control Muse -> Command Station

Muse controla diseño, widgets, perfiles, datos empujados y alertas.
Muse NO ejecuta comandos arbitrarios en la PC y NO entra desde internet.

Flujo:
1. Gerry pide cambio en chat.
2. Muse actualiza repo/config/scripts y verifica.
3. Agente local en PC jala la actualización, verifica hash, aplica.
4. Panel en cel viejo se refresca solo.
5. Acción crítica: confirmación en pantalla del panel + registro en log local.

Datos que Muse ya empuja hoy vía PhoneBox y que pasan a Command Station:
pedidos, filamento, ventas (script local 8 a.m.), avisos y checklist.

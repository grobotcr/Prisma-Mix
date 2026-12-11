# PRISMA MIX
**Descargar:** en Releases (columna derecha de GitHub) baja `PRISMA-MIX-Windows.exe` o `PRISMA-MIX-Mac-arm64.zip` / `-x64.zip` y ábrelo. No se instala nada más: todo va incluido. Para el iPad o el celular, abre Ajustes en la app de la computadora y usa la dirección de "IPAD Y CELULARES" en Safari o Chrome (misma red Wi-Fi).

Consolas compatibles: Behringer X32 / X32 Rack (OSC, puerto 10023), XR18 / X Air (10024) y WING / WING Rack (OSC, puerto 2223). Control real en X32 y XR18: mezcla, canal completo (ganancia, gate, compresor, EQ, envíos, DCA, grupos), efectos, EQ y compresor de salidas, escenas de la consola, RTA, nombres y colores. En la WING: lo mismo (incluye DCA y grupos de mute por etiquetas, efectos premium FX 1–4 y recorrer las escenas del show abierto); guardar escenas y el RTA se hacen en la consola. La WING aún no se ha probado con una consola física.

PRISMA MIX v1.3.1 — RTA como la consola
- El RTA (página RTA y detrás del EQ) se muestra tal como lo calcula la consola, sin suavizado extra de la app.
- X32: "Ajustes RTA" lee y cambia los ajustes de la propia consola: detector RMS/Peak, caída de 0.25 a 16 s y peak hold.

PRISMA MIX v1.3 — respuesta rápida
- Los cambios llegan a la consola mientras mueves el control (cada ~16 ms), no al soltarlo. Guardado local más liviano.
- Tiras de Mezcla: un solo botón Envíos (abre Canal → Envíos) en lugar de Mon 1 / Mon 2.
- Rueda del mouse en todos los faders (Shift = ajuste fino).
- RTA detrás de la curva del EQ (canal y salidas) en X32 y XR18, como Mixing Station; botón RTA y Pre/Post EQ.
- Escenas: botón Borrar en las escenas de PRISMA y en las de la consola (X32/XR18).
- DCA: color y nombre, también en la consola; escribir el nombre ya no se borra ni desconecta.
- WING: color de canal y de DCA con la paleta de la consola.

PRISMA MIX v1.2 — mejoras
- DCA: faders del mismo tamaño que en Mezcla y, al lado, la lista de canales de cada DCA para quitar (×) o agregar canales ahí mismo; el nombre del DCA se edita en la misma tarjeta.
- Barra de escenas de arriba: con la consola conectada muestra y carga las escenas de la consola (X32/XR18) o recorre el show de la WING.
- X32: efectos de inserción FX 5–8 (EQ gráfico, TruEQ, de-esser, compresores, enhancer, amplificadores…) e inserto por canal (Canal → Entrada); FX 1–4 tienen ahora los 61 tipos.
- WING: bandas de graves y agudos del EQ de canal (además de las 4 medias).

PRISMA MIX v1.1 — WING completa e iPad
- WING: modo y ratio del compresor, modo del gate (incluye Ducker), DCA y grupos de mute (etiquetas #D/#M), EQ y compresor de buses, Main y matrices, matrices con envíos, grupos de mute, talkback A/B, efectos premium (25 modelos con sus parámetros) y escena anterior/siguiente del show abierto. Rutas según "WING Remote Protocols" de Patrick-Gilles Maillot.
- App del iPad: ahora se compila automáticamente en GitHub y se publica sin firmar (PRISMA-MIX-unsigned.ipa).

PRISMA MIX v1.0 — todo en la consola
- Escenas de la consola: lista, cargar y guardar (X32: 100 escenas; XR18: 64 snapshots). Al cargar, la app vuelve a leer todo.
- Efectos reales: elige el tipo (27 reverbs, delays, modulación y tono) y mueve sus parámetros con perillas; el bus que alimenta cada efecto (X32) y el envío maestro (XR18).
- EQ de seis bandas y compresor de buses, Main LR y matrices (X32) y de buses y Main LR (XR18).
- Grupos de mute, talkback A/B (X32), matrices con fader y envíos (X32), mapeo de entradas por bloques de 8 (X32, incluida la tarjeta USB/X-LIVE).
- Nombre y color de cada canal se guardan en la consola (colores de la pantalla de la consola).
- X32: la ganancia sigue al preamp asignado a cada canal; si el canal no tiene preamp se oculta y el auto-gain lo salta. Medidor real del Main LR.
- Fuente del RTA elegida en la consola. App del iPad al mismo nivel.
- Tipos y parámetros de efectos tomados de magical-mixers (Apache 2.0); ver NOTICE.

PRISMA MIX v0.9 — auto-gain
- Auto-gain para la estructura de ganancia: el pico de cada canal no pasa de −18 dBFS (o el valor que elijas).
- "Ajustar una vez" (escucha 8 s) o "Seguimiento continuo" (baja enseguida si un pico pasa; sube máximo 1 dB cada 4 s; nunca más de 12 dB desde donde empezó).
- "Compensar con el fader": cada cambio de ganancia mueve el fader al revés para que la mezcla no cambie.
- Excluye canales por USB y los que elijas; deja quietos los canales que no responden al cambio.

PRISMA MIX v0.8 — procesamiento en la consola
- Ganancia, +48 V, polaridad, filtro, gate, compresor, EQ, Main LR, DCA y grupos de mute se leen y se cambian en la consola (X32, XR18; WING casi todo).
- Perillas tipo Ableton (arrastra, rueda del mouse, doble clic = valor inicial); envíos como faders; DCA con botones numerados.
- Fuente IN / USB por canal (XR18 y WING), RTA real de X32 y XR18, retornos y envíos de efectos, 45 presets por instrumento.
- Menú según la consola: la XR18 muestra 4 DCA y oculta lo que no tiene.

PRISMA MIX v0.7 — consola grafito
- Nueva mezcla: 16 canales a la vista en iPad horizontal y laptop (8 en vertical), Master fijo, franja con todos los canales, escenas en la barra superior y secciones abajo.
- Búsqueda automática de WING, X32 y XR18 en la red (Mac y Windows).
- Medidores reales de cada canal (y Main LR en XR18) en X32, WING y XR18; solo también en WING.
En Windows, descarga PRISMA-MIX-Setup-x64.exe desde Releases cuando esté disponible. El instalador incluye la ventana de escritorio, el mezclador y el motor de medición. Los scripts y requisitos de Python y Node que aparecen en las instrucciones de desarrollo solo se utilizan al ejecutar el código fuente. Para medir con la consola se necesita que Windows reconozca la X-USB.
PRISMA MIX v0.4 — EQ de salidas X32
Seis bandas táctiles independientes para buses, matrices y Main LR. Ajustes locales incluidos en escenas; no se envían al hardware. Canales: cuatro bandas.

PRISMA v0.3 — edición gráfica local
EQ: arrastrar bandas para frecuencia/ganancia, punto Q para ancho.
Compresor y gate: umbral y ratio/rango arrastrables.
Envolvente táctil: ataque, hold y release con escalas separadas.
Copiar/pegar por módulo entre canales, deshacer y restablecer.
Eventos touch para Safari 12 y mouse/teclado. Pendiente prueba en iPad físico.
No modifica hardware ni realiza mediciones de audio/RF.

PRISMA MIX v0.2 — ampliación de interfaz web

NOVEDADES
- RTA simulado: barras/curva, 31/100 bandas visuales, fuente, promedio,
  congelación, retención y reinicio de picos, EQ local superpuesto.
- Editor de canal: entrada/preamp/phantom/HPF/delay, gate, compresor,
  EQ de 4 bandas (tipo/frecuencia/ganancia/Q), envíos, inserto y salida.
- DCA, grupos de mute, matrices: planificación de miembros, niveles y envíos.
- Plan de routing X32: entradas, XLR, AES50 A/B, Card USB y Ultranet.
- Monitor/solo, talkback, oscilador y configuración general de referencia.
- Ajustes nuevos incluidos en las escenas JSON existentes.
- Adaptaciones para Safari 12: sintaxis, clonación, FileReader, diálogos,
  controles y estilos alternativos. Sin prueba en un iPad mini 3 físico.

Los controles nuevos son LOCALES; no procesan audio ni escriben hardware.
El RTA no es una medición real y no accede al micrófono del iPad.
El routing es una selección simplificada, no un mapa completo del firmware.
DCA y matrices son diseños de referencia; no simulan la suma de audio.
La sección Configuración > Cobertura detalla lo disponible y lo pendiente.
El puente conserva únicamente los controles básicos de v0.1 descritos abajo.

Pruebas: node --test test.mjs studio.test.mjs

PRISMA MIX v0.1 — edición experimental

El sitio publicado es un demo interactivo. El paquete local incluye la misma
interfaz y un puente OSC/UDP para probar control básico de hardware.
No hay todavía instaladores nativos para macOS, Windows, iOS o Android.
No se ha probado con una consola física: haz primero pruebas sin público.

INSTALAR EN MAC O WINDOWS
1. Instala Node.js 20 o posterior desde nodejs.org.
2. Descomprime prisma-local.zip.
3. Abre Terminal/PowerShell en la carpeta extraída.
4. Ejecuta: node bridge.mjs
5. Abre la dirección completa con ?key=... que imprime la terminal.
6. En Conectar mixer, selecciona modelo e IP de la consola.
El puente lee primero el estado completo. Si no lo recibe, rechaza el control.
La clave cambia en cada arranque; solo compártela con operadores autorizados.
Permite Node.js en el firewall únicamente para tu red privada.

WI-FI EN IPAD Y ANDROID
Conecta todos los equipos al mismo router, sin aislamiento de clientes.
X32 Rack: cable Ethernet entre consola y router; tablet/teléfono por Wi-Fi.
XR18: Ethernet al router o Wi-Fi cliente de la misma red.
Mantén el Mac/PC despierto con el puente abierto. En Safari/Chrome de la tablet
abre la URL Wi-Fi/LAN exacta con clave que muestra la terminal del Mac/PC.
No uses el enlace del demo para controlar hardware.
No se necesita Internet una vez descargado. Las fuentes externas tienen fallback.
El puente usa HTTP en la red local, no expongas el puerto a Internet ni lo uses
en una red pública. Cierra la terminal al terminar.

IMPLEMENTADO
- Demo táctil adaptable, canales por bancos, mute y solo visual, panorama.
- X32: 32 canales y 16 buses. XR18: 16 canales de preamp y 6 buses.
- Puente: faders, mute, panorama, envíos, niveles y mute de buses y LR.
- OSC: X32 UDP 10023 / XR18 UDP 10024; lectura y suscripción /xremote.
- Escenas locales con exportación/importación JSON; recuperar desconecta hardware.
- Biblioteca de 12 presets de diseño local para voz, instrumentos, máster y FX.
- Rack de referencia editable con tap tempo. Mapa de escenario editable.

PENDIENTE PARA CONTROL COMPLETO
- EQ/dinámica y efectos reales, ganancias, phantom, solo, medidores reales.
- Routing físico, entrada auxiliar estéreo 17/18 XR18, retornos FX, DCA/matrices.
- Recuperación de escenas en hardware y compatibilidad con .scn.
- Aplicaciones nativas sin puente y distribución firmada.
- Validación física y rendimiento con varios operadores.
El demo no procesa audio. Los medidores del demo son simulados y se desactivan
al conectar hardware. EQ/compresor/FX y mapeo son diseños locales en v0.1.
Los números de canal son la referencia real; los nombres iniciales son ejemplos.
Los cambios de canal vinculados/estéreo respetan la configuración de la consola.
Los presets son puntos de partida, no ajustes universales para cualquier micrófono.

PRUEBAS DE CÓDIGO
node --test test.mjs
Comprueban OSC, validación, permisos HTTP, sincronización con consola UDP simulada
para ambos modelos y rechazo de valores fuera de rango. No sustituyen prueba física.

REFERENCIAS DE PROTOCOLO
https://mediadl.musictribe.com/download/software/behringer/XAIR/X%20AIR%20Remote%20Control%20Protocol.pdf
https://github.com/pmaillot/X32-Behringer

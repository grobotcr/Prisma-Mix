# PRISMA MIX iOS — 1.1

Cada versión se compila automáticamente en GitHub (Xcode en macOS) y se publica en Releases como `PRISMA-MIX-unsigned.ipa`. Para instalarla en tu iPad hay que firmarla con tu cuenta de Apple (Sideloadly o AltStore con cuenta gratuita, o Xcode). La app tiene las mismas funciones que la versión de computadora, pero todavía no se ha probado en un iPad físico.

## Notas de la versión 0.5 (históricas)

Destino: iPad mini 3, iOS 12.5.7 (arm64); también interfaz universal de iPhone. No compilado ni probado en dispositivo. Este ZIP es código fuente, NO una IPA instalable.

## Qué contiene

Aplicación UIKit + WKWebView con interfaz incluida sin Internet; transporte OSC/UDP directo mediante Network.framework. Se lee todo el estado básico antes de habilitar escrituras. Faders, mute, panorama y envíos tienen transporte nativo; EQ, dinámica, FX, ruteo, RTA y escenas siguen siendo locales. Las etiquetas de canales son nombres del demo, no nombres leídos de la consola. No es una versión para usar en un servicio en vivo todavía.

## Compilación y prueba

1. En un Mac compatible, usar Xcode 15.x (Apple documenta soporte de dispositivos iOS 12). No asumir que el Xcode más reciente conserva ese soporte.
2. Abrir `PrismaMix.xcodeproj`. Elegir el target PrismaMix → Signing & Capabilities → tu equipo. Cambiar el bundle ID si es necesario. No compartir contraseñas ni certificados por chat.
3. Conectar el iPad por USB, confiar en el Mac, seleccionarlo y pulsar Run. Una cuenta Apple gratuita permite prueba personal con firma temporal; normalmente hay que reinstalar a los 7 días. La disponibilidad del aprovisionamiento debe verificarse en Xcode.
4. Con iPad y mixer en la misma LAN, abrir Conectar mixer e introducir la IP privada. La X32 necesita Ethernet al router. Una conexión fallida no habilita control.
5. Validar primero en una consola de prueba sin PA activo: lectura de estado, un fader, mute, panorama, un envío; cambios desde la consola; desconexión de Wi-Fi; regreso desde segundo plano. El RTA y medidores del demo no prueban conexión de audio.

`build-unsigned.sh` intenta crear una IPA **sin firmar** en un Mac. Esa salida necesita firma válida antes de instalarse y no se ha generado aquí. Para cuenta gratuita se prefiere Run desde Xcode. No hay certificado, perfil de aprovisionamiento ni cuenta de pago incluidos.

## Estado de verificación

Pruebas Node del puente previo: aprobadas. Adaptador JS: sintaxis validada. Plist/XML y estructura del paquete: validados. Compilación Swift, Interface Builder, firma, ejecución iOS 12, transporte UDP nativo y prueba física: pendientes; faltan Mac/Xcode y dispositivo conectado. No afirmar que esta fuente es compatible hasta completar esas pruebas.

Fuentes: https://developer.apple.com/xcode/system-requirements y https://developer.apple.com/help/account/basics/about-your-developer-account

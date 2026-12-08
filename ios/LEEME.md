# Palco para iPhone (app + widget), sin Mac

La app abre tu Palco de siempre (`ar2men.github.io/palco`) y trae un **widget** para la pantalla de inicio
con los partidos en vivo y los próximos de Liga MX, Premier, LaLiga y Champions. Tocar un partido abre Palco en ese partido.

## 1. Bajar el .ipa (lo compila GitHub)

1. En github.com/Ar2men/palco ve a **Actions → iOS**.
2. Abre la última ejecución en verde y, abajo en **Artifacts**, descarga **Palco-ipa**.
3. Descomprime el .zip: adentro está `Palco.ipa`.

Si no hay ninguna, dale **Run workflow** (se compila sola cada vez que cambia algo en `ios/`).

## 2. Instalarla con Sideloadly (Windows)

1. Instala **iTunes** (versión de apple.com, no la de Microsoft Store) y **Sideloadly** (sideloadly.io).
2. Conecta el iPhone por cable y toca **Confiar** en el teléfono.
3. En Sideloadly arrastra `Palco.ipa`, escribe tu **Apple ID** y dale **Start**.
   La contraseña o el código te los pide Sideloadly/Apple: escríbelos tú ahí.
4. En el iPhone: **Ajustes → General → VPN y gestión de dispositivos** → tu Apple ID → **Confiar**.
5. En iOS 16 o más nuevo activa **Ajustes → Privacidad y seguridad → Modo de desarrollador** (reinicia el iPhone).

## 3. Poner el widget

Mantén presionada la pantalla de inicio → **+** → busca **Palco** → elige tamaño chico, mediano o grande → **Agregar widget**.

## A tomar en cuenta

- Con Apple ID gratis la app **caduca a los 7 días**: vuelve a darle **Start** en Sideloadly (no se borran tus ajustes).
  Con la cuenta de desarrollador de Apple ($99/año) dura un año.
- El widget se actualiza cada ~5 min si hay partidos en vivo y cada ~30 min si no; iOS decide el momento exacto.
- El widget usa las ligas por defecto, no las que eliges dentro de Palco.
- Dentro de la app no funcionan las notificaciones web ni el botón de agregar al calendario; para eso sigue usando Palco desde Safari.

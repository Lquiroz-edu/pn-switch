# Peanuts Vertical

[Peanuts Native](https://github.com/igawa6/peanuts-native) (de igawa6) con tres cambios, como app aparte (`dev.nxnative.android.peanutsvt`) que se instala junto a la oficial:

- **Joy-Con como un solo mando:** el Joy-Con derecho juega como parte del izquierdo.
- **Juego en vertical por defecto** (Ajustes › Screens › Screen rotation: Automatic).
- **Two screens in one** (Ajustes › Screens, apagado por defecto): en un móvil sin segunda pantalla, la companion del juego se ve debajo de la imagen cuando el móvil está en vertical.

## Cómo se actualiza

Cada día el flujo [`compilar.yml`](.github/workflows/compilar.yml) mira si hay versión oficial nueva. Si la hay, aplica [`parche/joycon-vertical.patch`](parche/joycon-vertical.patch), compila con [`ci/compilar.sh`](ci/compilar.sh) y publica el APK en Releases. La app (con `update.txt` → `repo=Lquiroz-edu/peanut-switch`) avisa y se actualiza encima, sin perder partidas.

Si el parche choca con un cambio oficial, el flujo falla sin publicar nada y GitHub avisa por correo.

Código: el oficial (GPL-3.0-or-later, ver su repositorio) más el parche de este repositorio.

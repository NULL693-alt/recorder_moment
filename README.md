# recorder_moment

Grabador de clips estilo Medal: mantiene en memoria los ultimos N segundos de
lo que pasa en el monitor y, al apretar una tecla, guarda ese pedazo en un
`.mp4`. Graba **video + audio** (el sonido del sistema y tu microfono, en la
misma pista), tambien graba HDR (convirtiendolo a SDR) y funciona al mismo
tiempo que OBS, Discord o la Xbox Game Bar.

Trae una **interfaz grafica** (Dear ImGui sobre Direct3D 11): se abre una
ventana con el panel de ajustes y los botones de **Iniciar / Detener /
Guardar clip**, y se puede mandar a la **bandeja del sistema** (junto al
reloj). No hace falta consola ni tocar la linea de comandos.

Originalmente este proyecto era para Linux (CachyOS): la captura se hacia con
el portal XDG (`libportal` + PipeWire) y se codificaba en la GPU Intel con
VAAPI (`h264_vaapi`). Esa version ya no existe; el proyecto ahora es **solo
para Windows**.

Lo que cambio al migrar:

| Linux                                | Windows                                        |
| ------------------------------------ | ---------------------------------------------- |
| portal XDG + PipeWire (captura)      | DXGI Desktop Duplication (DirectX 11)          |
| `h264_vaapi` (GPU Intel)             | `h264_mf` / `h264_nvenc` / `h264_amf` / `libx264` |
| `signal(SIGINT)` para cortar         | `SetConsoleCtrlHandler` (Ctrl+C)               |

Se puede elegir el **codec**: **H.264** (se reproduce en todos lados) o
**AV1** (mejor calidad por Mbps: con un 30-40% menos de bitrate se ve igual).
El codificador se elige solo segun la GPU:

- H.264: `h264_mf` (Intel, por Media Foundation), `h264_nvenc` (NVIDIA), `h264_amf`
  (AMD) y, si ninguno anda, `libx264` (CPU).
- AV1: `av1_qsv` (Intel Arc), `av1_nvenc` (NVIDIA RTX 40+), `av1_amf` (AMD
  RX 7000+). Si la GPU no codifica AV1, se graba en H.264 y se avisa.

## Como funciona

Mientras corre, el programa:

1. Captura cada frame con **DXGI Desktop Duplication** (`dxgi_capture.*`), a
   **FPS constantes**: si la pantalla no cambia, repite el ultimo frame. Como
   Desktop Duplication no incluye el **cursor**, guarda su forma y posicion
   para dibujarlo aparte.
2. Lo convierte a NV12 **en la GPU** con dos shaders (`gpu_convert.*`): color
   BT.709, escalado a la resolucion de salida, el cursor encima y, si el
   monitor esta en **HDR** (scRGB), el paso a SDR usando el brillo del
   contenido SDR de Windows. A la CPU solo baja el NV12 ya listo, por varias
   texturas que se turnan para no frenar a la GPU.
3. Lo codifica con la GPU usando **FFmpeg** (`video_encoder.*`), con un
   keyframe cada 2 segundos.
4. En paralelo captura el **audio** con **WASAPI** (`audio_capture.*`): el
   sonido del sistema (loopback, o sea todo lo que suena) y el microfono, los
   mezcla en una sola pista (48 kHz, estereo) y la codifica en **AAC**
   (`audio_encoder.*`).
5. Guarda los paquetes de video y AAC ya comprimidos en un **buffer circular**
   (`clip_buffer.*`) con dos colas, que se podan solas para no crecer mas alla
   de la ventana pedida.
6. Cuando aprietas el **atajo** (F9 por defecto), busca el keyframe mas cercano al inicio de la ventana
   y escribe los ultimos N segundos de video y audio sincronizados en un `.mp4`
   nuevo.

`recorder.*` es el que junta todo: corre el bucle, maneja el atajo y el Ctrl+C.

## Estructura

```
src/
  main.cpp          arranque, modo GUI y modo --cli (linea de comandos)
  gui.*             ventana (Dear ImGui + Direct3D 11) y bandeja del sistema
  config.*          ajustes persistentes (%APPDATA%ecorder_moment)
  audio_devices.*   enumerar microfonos y dispositivos de salida
  dxgi_capture.*    captura de pantalla (DirectX 11)
  gpu_convert.*     conversion a NV12, escalado, HDR y cursor (shaders D3D11)
  video_encoder.*   codificacion H.264 / AV1 (FFmpeg)
  audio_capture.*   captura de audio (WASAPI: sistema + microfono)
  audio_encoder.*   codificacion de audio (AAC, FFmpeg)
  clip_buffer.*     buffer circular de los ultimos N segundos
  clip_editor.*     recortar clips (sin recodificar) y la vista previa del editor
  recorder.*        orquesta todo y maneja los atajos
third_party/
  imgui/            Dear ImGui (solo el core + backends de Win32 y D3D11)
resources/
  recorder.rc       icono y metadatos de version del .exe
  app.ico           icono (ventana, bandeja y explorador)
```

## Requisitos

- Windows 10 u 11 (64 bits).
- Una GPU. Con la Intel Arc B580 que esta en esta maquina se usa `h264_mf`
  (Media Foundation), o sea que la codificacion no carga la CPU.
- Un dispositivo de salida de audio (para el sonido del sistema) y, si queres
  que se escuche tu voz, un microfono. Si no hay microfono igual graba, solo
  que sin tu voz.
- **No hace falta instalar nada mas**: el compilador y FFmpeg ya vienen
  dentro de `tools/` (ver abajo).

## Herramientas incluidas en `tools/`

El proyecto trae todo lo que necesita para compilar, asi no hay que instalar
nada ni tocar variables de entorno del sistema:

- `tools/mingw64/` — MinGW-w64 (g++ 16.2.0) con `mingw32-make` y `cmake`.
- `tools/ffmpeg/` — FFmpeg: headers en `include/`, librerias de importacion en
  `lib/` y las DLLs en `bin/`.

Si alguna vez borras `tools/` y queres reconstruirlo, se pueden bajar de:

- MinGW-w64: <https://github.com/brechtsanders/winlibs_mingw/releases>
  (build `x86_64-posix-seh-ucrt`, la variante `.7z`).
- FFmpeg: <https://github.com/BtbN/FFmpeg-Builds/releases> (build *shared*).

## Compilar

Desde PowerShell, parado en la carpeta del proyecto:

```powershell
# 1. Poner el compilador que viene en tools/ al frente del PATH
$env:Path = "$PWD\tools\mingw64\bin;" + $env:Path

# 2. Configurar el proyecto (hay que rehacerlo si borras la carpeta build/)
cmake -S . -B build -G "MinGW Makefiles" -DCMAKE_CXX_COMPILER=g++ -DCMAKE_MAKE_PROGRAM=mingw32-make

# 3. Compilar
cmake --build build
```

Queda `build\recorder.exe`, y las DLLs de FFmpeg se copian solas al lado del
ejecutable (por eso se puede mover la carpeta `build/` a otra maquina y corre
igual).

## Ejecutar

### Interfaz grafica (por defecto)

Doble clic en `build\recorder.exe` (o desde PowerShell, `.\build\recorder.exe`).
Se abre una ventana con:

- **Carpeta de clips**: donde se guardan los `.mp4` (boton *Carpeta...* para
  elegirla). Si no existe, se crea; por defecto es `Videos\recorder_moment`.
- **Atajo para guardar un clip**: F9 por defecto. Con *Cambiar* se aprieta la
  tecla o combinacion nueva (por ejemplo `Ctrl+Shift+S`); Esc cancela. Se
  detecta con un hook de teclado, asi que no se pierde ninguna pulsacion y la
  tecla le sigue llegando al juego.
- **Monitor**: por nombre y resolucion (por ejemplo `1: LG ULTRAGEAR
  (1920x1080, principal)`).
- **FPS**, **Bitrate de video** y **Duracion del buffer** (segundos).
- **Codec de video**: *H.264* o *AV1* (ver arriba). Para ver los clips AV1
  con las apps de Windows hace falta la "Extension de video AV1" (gratis en
  Microsoft Store); VLC, Chrome y Discord ya los reproducen.
- **Resolucion de salida**: *Nativa* (la del monitor) o una altura menor
  (2160p/1440p/1080p/720p/480p/360p) para que los clips pesen menos.
- **Grabar el cursor del mouse**: si se desmarca, los clips salen sin cursor.
- **Grabar audio** y **Grabar microfono**, mas dos desplegables para elegir el
  dispositivo de salida y el **microfono** (con *Refrescar dispositivos*),
  un **volumen del microfono** (0–1000%) y el **bitrate de audio** (64–320
  kbps).
- **Pistas separadas**: si se marca, el clip lleva 3 pistas de audio: la
  *Mezcla* (la que suena en cualquier reproductor), solo el *Sistema* y solo el
  *Microfono*, para ajustarlas por separado en un editor.
- **Iniciar** / **Detener** y **Guardar clip**, con el estado en vivo
  (frames capturados y cuanto llena el buffer). Al guardar aparece un cartel
  "Clip guardado" arriba a la derecha (no sale en los clips) y suena un tono
  (se puede apagar con **Sonido al guardar un clip**).
- **Empezar a grabar al abrir el programa**: arranca la grabacion sola.
- **Minimizar a la bandeja al cerrar**: si esta marcado, cerrar la ventana no
  sale del programa, lo deja en la **bandeja del sistema** (icono junto al
  reloj). Desde ahi, click derecho para *Mostrar*, *Iniciar/Detener*,
  *Guardar clip*, *Abrir carpeta de clips*, *Mostrar el ultimo clip* o
  *Salir*. Escondida en la bandeja, la ventana no gasta CPU ni GPU.
- **Iniciar con Windows**: si esta marcado, el programa se abre solo al
  encender la PC (con `--startup`). Si ademas esta marcado *Minimizar a la
  bandeja al cerrar*, arranca escondido en la bandeja; para que tambien grabe,
  marca *Empezar a grabar al abrir el programa*. Abierto a mano siempre muestra
  la ventana. Se puede desactivar destildando la casilla (no toca nada mas de
  tu sistema).

Los ajustes se guardan solos en `%APPDATA%\recorder_moment\recorder_config.ini`
(asi funciona aunque el `.exe` este en una carpeta protegida), y la proxima vez
arranca como lo dejaste. Si venis de una version que los guardaba al lado del
`.exe`, se leen de ahi la primera vez.

### Recortar clips

La pestaña **Recortar clips** es un editor sencillo para quedarte solo con el
momento bueno de un clip:

1. Elegi el clip en la lista (estan los de tu carpeta, el mas nuevo primero; se
   abre solo) o con **Abrir otro...**. Desde la bandeja tambien esta
   *Recortar el ultimo clip*.
2. Miralo: **Espacio** o clic en el video para reproducir/pausar (con sonido),
   las **flechas** saltan 1 s, y se puede hacer clic o arrastrar en la linea de
   tiempo.
3. Marca el tramo: **Marcar inicio (I)** y **Marcar fin (O)** en el cuadro que
   se ve, o arrastra los bordes verde (inicio) y rojo (fin) en la linea de
   tiempo. **Ver el recorte** reproduce solo ese pedazo.
4. **Guardar recorte**: lo escribe en la carpeta **`Clips Edit`** (dentro de
   la carpeta de clips, separado por juego: `Clips Edit\VALORANT\clip_....mp4`)
   y abre el recorte. Si esta marcado *Borrar el clip original al guardar*
   (viene marcado), el clip largo se manda a la **Papelera**, asi que si te
   arrepentis lo podes recuperar de ahi.

Con **Una carpeta por juego** (en los ajustes, viene marcado) cada clip se
guarda en una subcarpeta con el nombre del juego que tenia el foco al
guardarlo: `VALORANT\`, `Rocket League\`... El nombre sale del `.exe` del juego
(o del titulo de la ventana); el escritorio va a `Escritorio\`. Si guardas
desde la ventana del programa, usa el ultimo juego que tuvo el foco.

El recorte copia el video y el audio tal cual (todas las pistas, con sus
nombres), asi que es **instantaneo y sin perder calidad**. La contra es que el
inicio tiene que caer en un cuadro clave (keyframe): en los clips de este
programa hay uno cada 2 s, y el editor ya corre el inicio al keyframe anterior
para que veas exactamente desde donde va a empezar.

### Linea de comandos (`--cli`)

Si preferis la version de consola (sin ventana), pasa `--cli`:

```powershell
.\build\recorder.exe --cli                                 # carpeta actual, monitor 0, 60 fps, 12000 kbps, 120 s, con audio
.\build\recorder.exe --cli clips                           # guarda en la carpeta clips\
.\build\recorder.exe --cli clips 1                         # el monitor 1
.\build\recorder.exe --cli clips 1 60 20000 60             # monitor 1, 60 fps, 20 Mbps, clips de 60 s
.\build\recorder.exe --cli clips 0 60 12000 120 --no-audio # solo video, sin audio
```

Los argumentos son, en orden:

```
recorder.exe --cli [carpeta_salida] [monitor] [fps] [kbps] [segundos] [--no-audio]
```

Todos son opcionales; los valores por defecto son la **carpeta actual**,
monitor `0`, `60` fps, `12000` kbps y clips de **120 segundos**. El audio
(sistema + microfono) viene **activado por defecto**; `--no-audio` lo apaga.

Mientras graba te muestra el estado en la consola:

```
[captura] monitor #0: 1600x900, formato SDR
Capturando el monitor #0. Con audio (sistema + microfono). Apreta F9 para guardar los ultimos 120 s en un clip. Ctrl+C para salir.
[audio] 48000 Hz, 2 canales (sistema + microfono)
[audio] codificador: aac @ 48000 Hz, 160 kbps
[ffmpeg] listo: 1600x900 @ 60 fps, 12000 kbps (codificador: h264_mf)
[grabando] 3600 frames | buffer 60 s / 120 s | F9 = guardar clip | Ctrl+C = salir
```

- **F9** → guarda los ultimos N segundos en un `.mp4` con nombre
  `clip_AAAAMMDD_HHMMSS.mp4`.
- **Ctrl+C** → sale limpiamente.

```
[clip] guardando ultimos 120 s en .\clip_20261031_220630.mp4 ...
[clip] listo: .\clip_20261031_220630.mp4 (120 s, 7200 frames)
```

## Pruebas automaticas

`tests/recorder_tests.cpp` prueba lo que no necesita grabar la pantalla: el
buffer de clips (poda sin perder el keyframe, clip con 3 pistas de audio leido
de vuelta con FFmpeg), la config (guardar/leer, ajustes viejos, valores raros),
la conversion de color en la GPU (colores, escalado, cursor), AV1 y el editor
(recorte con sus pistas y tiempos, y el reproductor de la vista previa). Se compila
junto con el programa y se corre con:

```powershell
ctest --test-dir build --output-on-failure
```

## Compartir (carpeta portable)

Para pasarle el programa a alguien, corre `package.ps1`: arma una carpeta
portable con el `.exe` y las DLLs de FFmpeg, y un `.zip` listo para mandar:

```powershell
$env:Path = "$PWD\tools\mingw64\bin;" + $env:Path
cmake --build build
.\package.ps1
```

Queda en `dist\recorder_moment\` (carpeta) y `dist\recorder_moment.zip`. La otra
persona solo descomprime y hace doble clic en `recorder.exe`: no necesita
instalar nada.

## Cosas a tener en cuenta

- **Desktop Duplication captura monitores enteros, no ventanas sueltas.** No
  se puede grabar "solo el juego" sin agregar recorte despues.
- Si un juego esta en **pantalla completa exclusiva**, algunos drivers no
  entregan los frames. Usa **pantalla completa sin bordes** (borderless).
- **HDR:** si el monitor esta en HDR, el programa pide el frame en scRGB y lo
  convierte a SDR (H.264). No es un HDR "real" (no se guarda con metadatos
  HDR), pero el video sale con los colores correctos y se ve en cualquier
  reproductor.
- **Audio:** se graba el sonido del sistema (todo lo que suena: juego, musica,
  Discord, videos) mas el microfono por defecto, mezclados en **una sola pista
  AAC**. Si no hay microfono, sigue andando solo con el sistema. Si no hay
  ningun dispositivo de audio, el programa avisa y graba solo video. Con
  `--no-audio` ni siquiera intenta capturar audio.
- **Varias capturas a la vez:** en Windows 10/11 se pueden tener varias
  capturas del mismo monitor simultaneamente, asi que el programa puede correr
  mientras OBS, Discord o la Game Bar estan capturando. Si el sistema responde
  "no se puede ahora" (`DXGI_ERROR_NOT_CURRENTLY_AVAILABLE`), el programa
  reintenta solo unas cuantas veces en vez de abortar.
- Si cambia la resolucion del monitor en medio de una grabacion, la captura se
  reconecta sola; si el tamano cambio, avisa y corta (no se puede cambiar el
  tamano del video a mitad de camino).

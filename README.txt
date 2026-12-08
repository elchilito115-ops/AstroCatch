ASTRO CATCH  -  v1.0  -  Juego movil (Android) hecho con Godot 4.2+
====================================================================

DESCRIPCION
  Juego tactil de "recolectar": arrastra la nave por la parte baja de la
  pantalla, atrapa lo que cae y esquiva las bombas. Pantalla vertical 720x1280.
  Todo el arte se dibuja por codigo (sin imagenes externas); el audio fue
  sintetizado y es original.

COMO SE JUEGA
  - Estrella dorada  : +1 punto
  - Gema morada      : +5 puntos
  - Corazon          : +1 vida (maximo 5)
  - Bomba            : -1 vida y reinicia el combo
  - COMBO: atrapar cosas seguidas (menos de 2.5 s entre una y otra) sube el
    multiplicador hasta x4.
  - Empiezas con 3 vidas. La dificultad (velocidad y cantidad de bombas)
    aumenta con el tiempo. El record se guarda en el telefono.
  - En PC: mouse o flechas izquierda/derecha; Esc = pausa.

COMO ABRIRLO EN GODOT
  1) Descomprime el .zip.
  2) Abre Godot 4.2 o superior > Importar > selecciona project.godot.
  3) Presiona F5 para jugar.

COMO OBTENER EL APK
  Opcion A - Automatica (GitHub Actions, sin instalar nada)
    1) Crea un repositorio en GitHub y sube TODO el contenido de esta carpeta
       (incluida la carpeta oculta .github) a la rama main.
    2) Entra a la pestana Actions y espera a que termine "Build APK v1.0".
    3) En la seccion Releases del repositorio aparece "ASTRO CATCH v1.0" con
       el archivo AstroCatch_v1.0.apk. Ese es el enlace publico de descarga.
  Opcion B - Manual (Godot)
    1) Editor > Administrar plantillas de exportacion > descargar.
    2) Editor > Editor Settings > Export > Android: ruta del Android SDK y
       del JDK 17, y crear un debug keystore.
    3) Proyecto > Exportar > preset "Android" > Exportar proyecto.
       Salida: build/AstroCatch_v1.0.apk

DATOS DE LA VERSION
  Version: 1.0 (version/code 1)   Paquete: com.astrocatch.game
  Motor: Godot 4.2 (GL Compatibility)   Arquitecturas: arm64-v8a, armeabi-v7a

ARCHIVOS
  project.godot        configuracion del proyecto
  main.tscn / main.gd  escena y toda la logica (menu, juego, pausa, fin)
  icon.svg             icono de la app
  audio/               efectos de sonido (.wav)
  export_presets.cfg   preset de exportacion Android
  .github/workflows/   compilacion automatica del APK

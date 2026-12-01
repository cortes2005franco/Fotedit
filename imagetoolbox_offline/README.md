# Fotedit — evaluación de Image Toolbox FOSS
Origen: https://github.com/T8RIN/ImageToolbox
Versión estable localizada: 4.2.0
Revisión fija: 4e0c2133e44fb298323fe6b21c723b3fff1c7505
Licencia de origen: Apache-2.0. Conservar licencia, avisos, atribuciones y las condiciones específicas de recursos y dependencias. No utilizar APK de terceros ni firmas del autor.
## Alcance
Se prepara una adaptación del código existente para Android, no una reimplementación Flutter. La compilación de iOS requeriría una portabilidad independiente. El repositorio Fotedit sigue público, sin fotografías ni datos privados.
Conservar herramientas de edición local, collage, capas y texto cuando se verifiquen sus capacidades. Priorizar las opciones utilizadas de GridArt, Polish y CapCut. No añadir anuncios, IA, plantillas, stickers, ayuda, Multi Encajar, estilo libre, cuentas ni Firebase. No otorgar permiso de Internet. No se afirma equivalencia completa con GridArt.
## Etapa 1
El workflow descarga la revisión original exacta sin ejecutar sus scripts ni guardar credenciales en el checkout. Genera inventarios de permisos, dependencias declaradas, módulos y referencias a servicios de red/analítica; aplica una política inicial de manifiesto y verifica el XML fuente. No compila ni publica un APK. Los archivos de informe no son una auditoría de seguridad completa.
Permisos INTERNET, ACCESS_NETWORK_STATE, contactos, ubicación, acceso total a archivos, anuncios, estado del teléfono y proyección de pantalla se bloquean en el manifiesto principal con herramientas de fusión Android. El selector de fotos y exportación deberán probarse sin acceso total a almacenamiento. Se desactivan backup y tráfico HTTP en claro. Los módulos no necesarios y las dependencias de IA todavía existen; hay que retirarlos y revisar sus rutas antes de compilar una versión de uso.
## Puertas de salida
- Revisar el código, incluidos JNI, plugins Gradle, dependencias transitivas y licencias; quitar módulos innecesarios, IA y rutas externas (incluyendo intent a otros programas).
- Compilar FOSS con identidad distinta, verificar manifiesto fusionado de la APK, firma, componentes exportados y dependencias; analizar binario sin prometer riesgo cero. No publicar si falta alguna comprobación.
- Probar edición, persistencia, exportación, galería y selección en un Android físico. Sin sincronización ni cuentas.
- La restricción anterior de dos dependencias directas correspondía al prototipo Flutter: Image Toolbox requiere muchas dependencias, no se puede adoptar bajo ese límite.

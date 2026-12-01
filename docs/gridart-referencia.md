# Rediseño Fotedit — referencia GridArt

## Investigación externa (2026-12-01)
- Paquete: photoeditor.layout.collagemaker. Google Play: https://play.google.com/store/apps/details?id=photoeditor.layout.collagemaker
- Versión más reciente localizada: 2.463.229, publicada en APKMirror el 13 de noviembre de 2026. https://www.apkmirror.com/apk/photo-editor-collage-maker/collage-maker-photo-editor-photo-collage/collage-maker-photo-editor-2-463-229-release/
- La ficha describe edición individual, filtros, recorte, texto, dibujo, marcos, rotación, volteo, fondos y collages con diseños y bordes personalizables. Anuncia hasta 100 fotos y más de 100 diseños; esto no equivale a verificar su comportamiento ni el límite real por dispositivo.
- Novedades publicadas: organización de fuentes, alineación y diseños de texto, limpieza de caché; IA expresamente excluida.
- Capturas promocionales: rejillas de varios tamaños, separaciones asimétricas y formas; no se han inspeccionado todos los submenús de la app instalada. Sin acceso funcional a un emulador interactivo en esta sesión. No se usará código, marca ni recursos gráficos propietarios de GridArt.

## Alcance solicitado
Base: editor de foto individual y collage en una interfaz original de organización equivalente a GridArt. Excluir IA, ayuda, plantillas, pegatinas, Multi Encajar, Estilo libre, publicidad. No excluir Encajar individual. No publicar material privado del usuario.

## Pantallas y pruebas de aceptación
- Inicio: edición, collage, proyectos locales; sin promociones. Mantener incorporación posterior de fotogramas y sincronización.
- Editor: lienzo dominante, tema oscuro, barra superior volver/deshacer/rehacer/guardar/menú, barra inferior horizontal contextual con iconos. Sin barras duplicadas, botones inertes ni deslizadores permanentes fuera de su herramienta.
- Encajar: proporción original, personalizada y formatos indicados en inventario; fondo sólido, transparente, degradado, foto y desenfoque; escala y desplazamiento de foto sin cambiar el lienzo.
- Recortar: tiradores, cuadrícula, dimensiones, libre y proporciones, rotación precisa, 90 grados, volteos, perspectiva, cancelar/aplicar. Original intacto.
- Texto: teclado, fuentes propias y recientes (TTF/OTF), estilo, curva; color, opacidad, tamaño, fondo, márgenes horizontal/vertical, radio, contorno, sombra, alineación, espaciado, interlineado, mayúsculas/minúsculas; copiar contenido y duplicar capa conservando estilo. Verificar controles y exportación visual equivalente.
- Foto base: tocar para seleccionar; bloquear, reemplazar, girar, ajustar, rellenar, volteos, acercar/alejar y cuatro direcciones; cambios no afectan texto ni otras capas.
- Fotos adicionales: selección múltiple, posición, giro, tamaño, orden, contorno, recorte, borrador manual y filtros. Tiradores manipulables y guías visibles solo al editar.
- Filtros y ajustes: categorías, intensidad, comparación con original, restablecer; brillo, contraste, temperatura, saturación, desvanecimiento, luces, sombras, tinte, matiz, viñeta, nitidez, grano. Crear efectos propios sin copiar recursos comerciales.
- Collage: diseños rectangulares, asimétricos y diagonales y formas; probar cantidad de fotos, separación interior, margen exterior, redondeo, fondos, reemplazar e intercambiar celdas. Ampliar capacidad de forma comprobada en dispositivos, sin prometer 100 fotos antes de pruebas de memoria.
- Dibujo, marcos y decorativos no basados en pegatinas: verificar alcance exacto antes de implementar.
- Borradores: guardado por edición, recuperación tras cierre forzado, conservar fuentes y medios, duplicar proyecto, no depender de una exportación previa.
- Exportación PNG/JPG a resolución seleccionable desde originales; transparencia real; no prometer que una ampliación genera detalle inexistente. Pruebas de galería y resolución; medir tiempo de arranque y exportación.
- iOS: mantener código compartido Flutter y verificar compilación macOS antes de afirmar compatibilidad operativa.
- Google Drive y captura de fotogramas: requisitos previos conservados; no implementados ni verificados. OAuth oficial, permisos mínimos, almacenamiento seguro, local primero.

## Estado
Este documento es un inventario inicial basado en fuentes públicas y referencias previas, no un análisis exhaustivo de la aplicación en ejecución. No se ha cambiado main ni publicado otra APK por este documento. Completar inspección interactiva y pruebas de interfaz antes de declarar paridad.

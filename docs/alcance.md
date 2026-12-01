# Alcance de Fotedit 0.1.0

Fuente: inventario escrito y 69 capturas descritas por el propietario. No se incorporan marcas, recursos privados, plantillas, publicidad ni herramientas de IA.

## Implementación inicial (pendiente de CI y pruebas físicas)
- Proyectos locales, persistencia JSON con reemplazo atómico y revisión; duplicación, recuperación, borrado y renombrado.
- Foto principal independiente, capas de fotos y texto, zoom/encuadre sin alterar el original, giro, volteo, encajar/rellenar y reemplazo; guardar en galería.
- Formato del lienzo, fondos sólidos, transparentes, degradados, personalizados y desenfoque; collage rectangular básico hasta 20 fotos, márgenes y separación.
- Textos editables, copiar al portapapeles y duplicar, importar TTF/OTF, color, tamaño, opacidad, fondo, contorno, sombra, alineación y espaciado.
- Exportación PNG/JPG a resolución configurable; render desde originales.
- Base compartida Android/iOS. La configuración de iOS requiere Xcode y firma.

## Pendiente
- Verificar compilación, autoguardado frente a cierres forzados, memoria y rendimiento en dispositivos reales; no se promete ausencia de errores.
- Google Drive OAuth, sincronización de proyecto y recursos, resolución de conflictos.
- Fotogramas con extracción nativa, lote de hasta 9, línea de tiempo con miniaturas y zoom.
- Recorte con tiradores, perspectiva, curvas de texto, cuentagotas real, guías inteligentes, borrador manual, filtros completos y ajustes restantes (reflejos, grano, etc.).
- Diseños diagonales y de formas de collage, intercambiar celdas, selector especializado y demás detalles de las referencias.
- Incorporar capturas restantes. No se incluyen Embellecer, Plantillas, ayuda ni IA.

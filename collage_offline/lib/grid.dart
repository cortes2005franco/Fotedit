import 'dart:ui';

/// Celdas normalizadas (0..1) para [count] fotos, minimizando la deformación.
/// La última fila se reparte a lo ancho si no se llena.
List<Rect> autoGrid(int count, double ratio) {
  if (count <= 0) return const [];

  var bestCols = 1;
  var bestScore = double.infinity;

  for (var cols = 1; cols <= count; cols++) {
    final rows = (count / cols).ceil();
    final cellAspect = (ratio * rows) / cols;
    final holes = cols * rows - count;
    final score = (cellAspect - 1).abs() + holes * 0.35;
    if (score < bestScore) {
      bestScore = score;
      bestCols = cols;
    }
  }

  final rows = (count / bestCols).ceil();
  final cells = <Rect>[];
  var left = count;

  for (var r = 0; r < rows; r++) {
    final inRow = left >= bestCols ? bestCols : left;
    final w = 1 / inRow;
    for (var c = 0; c < inRow; c++) {
      cells.add(Rect.fromLTWH(c * w, r / rows, w, 1 / rows));
    }
    left -= inRow;
  }
  return cells;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:collage_studio/grid.dart';
import 'package:collage_studio/main.dart';

void main(){
  test('autoGrid cubre el lienzo sin superposición',(){
    for(final ratio in ratios.values){
      for(var n=1;n<=20;n++){
        final cells=autoGrid(n,ratio);expect(cells.length,n);
        var area=0.0;
        for(var i=0;i<cells.length;i++){
          final r=cells[i];area+=r.width*r.height;
          expect(r.left,greaterThanOrEqualTo(0));expect(r.top,greaterThanOrEqualTo(0));
          expect(r.right,lessThanOrEqualTo(1.000001));expect(r.bottom,lessThanOrEqualTo(1.000001));
          for(var j=0;j<i;j++){
            final intersection=r.intersect(cells[j]);
            expect(intersection.width>1e-9&&intersection.height>1e-9,isFalse);
          }
        }
        expect(area,closeTo(1,1e-9));
      }
    }
  });
  testWidgets('Pantalla inicial',(tester)async{
    await tester.pumpWidget(const App());
    expect(find.text('Fotedit'),findsOneWidget);
    expect(find.text('Elegir fotos'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}

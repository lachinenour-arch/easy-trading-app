import 'package:easy_trade/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:easy_trade/guard.dart';
import 'package:easy_trade/main.dart' show EasyTradeApp, DeskTab;

void main(){
  testWidgets('portfolio works with no server and no prices',(tester) async {
    Position? added;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:DeskTab(
      quotes:const {}, settings:const AppSettings(), positions:const [],
      engineOnline:false,openChart:(_){},onRefresh:()async{},
      onAddPosition:(p)async{added=p;},onDeletePosition:(_)async{},
    ))));
    expect(find.text('Unavailable'),findsOneWidget);
    await tester.tap(find.text('Add holding'));
    await tester.pumpAndSettle();
    final fields=find.byType(TextField);
    await tester.enterText(fields.at(0),'comi');
    await tester.enterText(fields.at(1),'3');
    await tester.enterText(fields.at(2),'10');
    await tester.ensureVisible(find.text('Save Position'));
    await tester.tap(find.text('Save Position'));
    await tester.pumpAndSettle();
    expect(added?.symbol,'COMI');
    expect(added?.costBasis,30);
  });

  test('application entry point compiles', () {
    expect(const EasyTradeApp(), isA<EasyTradeApp>());
  });
  test('proxy alone is insufficient',(){
    expect(engineReady({'status':'ok','engine':null}),isFalse);
    expect(engineReady({'status':'ok','engine':'python'}),isTrue);
    expect(()=>engineRows({'source':'sandbox','positions':[]},'positions'),throwsFormatException);
    expect(engineRows({'source':'engine','positions':[]},'positions'),isEmpty);
  });
  test('long plan input validation',(){
    for(final v in ['','NaN','Infinity','-5','0','101']){
      expect(validBudget('50000',v),isFalse);
    }
    expect(validPlan('100','1','20','22','30','1'),isFalse);
    expect(validPlan('100','1','20','18','30','0'),isFalse);
    expect(validPlan('100','1','20','18','30','1'),isTrue);
  });
}

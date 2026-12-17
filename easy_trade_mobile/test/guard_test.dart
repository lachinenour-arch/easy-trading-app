import 'package:flutter_test/flutter_test.dart';
import 'package:easy_trade/guard.dart';
import 'package:easy_trade/main.dart' show EasyTradeApp;

void main(){
  test('application entry point compiles', () {
    expect(const EasyTradeApp(), isA<EasyTradeApp>());
  });
  test('proxy alone is insufficient',(){
    expect(engineReady({'status':'ok','cpp_engine_online':false}),isFalse);
    expect(engineReady({'status':'ok','cpp_engine_online':true}),isTrue);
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

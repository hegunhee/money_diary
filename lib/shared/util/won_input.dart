import 'package:flutter/services.dart';
import 'package:money_diary/shared/util/won_format.dart';

/// 쉼표가 섞인 입력값에서 금액을 읽습니다. 숫자가 없으면 0입니다. 부호는 보지 않습니다.
int parseWon(String text) =>
    int.tryParse(text.replaceAll(RegExp('[^0-9]'), '')) ?? 0;

/// [parseWon]처럼 읽되, '-'로 시작하면 음수로 읽습니다. 잔액처럼 음수가 될 수 있는 값에 씁니다.
int parseSignedWon(String text) {
  final amount = parseWon(text);
  return text.trimLeft().startsWith('-') ? -amount : amount;
}

/// 숫자만 받아 세 자리마다 쉼표를 넣는 입력 포매터
///
/// [allowNegative]가 true면 '-'를 치는 대로 앞에 붙여 음수를 적을 수 있습니다.
class WonInputFormatter extends TextInputFormatter {
  WonInputFormatter({this.allowNegative = false});

  /// 입력을 막는 자릿수 (억 단위까지)
  static const maxDigits = 12;

  /// 적을 수 있는 가장 큰 금액
  static const maxAmount = 999999999999;

  final bool allowNegative;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length > maxDigits) {
      return oldValue;
    }
    final amount = parseWon(digits);
    final negative = allowNegative && newValue.text.contains('-');
    final text = [
      if (negative) '-',
      if (amount != 0) formatWon(amount),
    ].join();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

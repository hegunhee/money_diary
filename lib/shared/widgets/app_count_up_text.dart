import 'package:flutter/material.dart';

/// 금액이 바뀌면 이전 값에서 새 값까지 숫자를 굴려 보여 주는 글자입니다.
///
/// 처음 그릴 때는 0에서 올라갑니다. 기기에서 움직임 줄이기를 켜 두면 굴리지 않고 바로
/// 새 값을 보여 줍니다.
class AppCountUpText extends StatelessWidget {
  const AppCountUpText(
    this.value, {
    required this.format,
    required this.style,
    super.key,
  });

  /// 마지막에 보여 줄 값
  final int value;

  /// 굴리는 중의 값을 글자로 바꿉니다.
  final String Function(int value) format;

  final TextStyle style;

  static const _duration = Duration(milliseconds: 600);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    tween: IntTween(begin: 0, end: value),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration,
    curve: Curves.easeOutCubic,
    builder: (context, shown, _) => Text(format(shown), style: style),
  );
}

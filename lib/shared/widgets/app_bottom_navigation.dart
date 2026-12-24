import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/controllers/main_tab_controller.dart';

/// 하단 탭 바 (홈 · 자산 · 분석)
class AppBottomNavigation extends ConsumerWidget {
  const AppBottomNavigation({super.key});

  static const _height = 64.0;

  /// 뒤 내용이 비치는 정도. 글자·아이콘이 뒤 내용과 섞이지 않을 만큼만 비칩니다.
  static const _surfaceOpacity = 0.55;

  static const _blurSigma = 20.0;

  static IconData _icon(MainTab tab) => switch (tab) {
    MainTab.home => Icons.home_outlined,
    MainTab.assets => Icons.account_balance_wallet_outlined,
    MainTab.report => Icons.pie_chart_outline,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final selected = ref.watch(mainTabProvider);
    // 화면 아래에 둥글게 떠 있는 유리 바. 탭 화면이 이 바 밑과 둘레까지 이어져(MainScreen 의 extendBody)
    // 흐린 내용이 비쳐 보입니다.
    final shape = BorderRadius.circular(AppRadius.full);
    // 바 둘레와 시스템 내비게이션 영역으로 지나가는 내용은 아래로 갈수록 화면 바탕색에 묻히게 합니다.
    // 그렇지 않으면 시스템 버튼 뒤로 목록 글자가 또렷이 비칩니다.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.6],
          colors: [
            colors.background.withValues(alpha: 0),
            colors.background,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            0,
            AppSpacing.gutter,
            AppSpacing.sm,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              boxShadow: [
                BoxShadow(
                  color: colors.scrim.withValues(alpha: 0.18),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: shape,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _blurSigma,
                  sigmaY: _blurSigma,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: _surfaceOpacity),
                    borderRadius: shape,
                    // 유리 가장자리에 빛이 맺힌 것처럼 글자색을 옅게 깐 선을 두릅니다(라이트는 어둡게, 다크는 밝게).
                    border: Border.all(
                      color: colors.textPrimary.withValues(alpha: 0.12),
                    ),
                  ),
                  child: SizedBox(
                    height: _height,
                    child: Row(
                      children: [
                        for (final tab in MainTab.values)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: tab == selected,
                              child: InkResponse(
                                onTap: () {
                                  if (tab != selected) {
                                    HapticFeedback.selectionClick();
                                  }
                                  ref
                                      .read(mainTabProvider.notifier)
                                      .select(tab);
                                },
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _icon(tab),
                                      size: 24,
                                      color: tab == selected
                                          ? colors.primary
                                          : colors.textSecondary,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'nav.${tab.name}'.tr(),
                                      style: AppTypography.labelSm.copyWith(
                                        color: tab == selected
                                            ? colors.primary
                                            : colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

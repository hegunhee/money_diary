import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';

/// Analytics 저장소 Provider
final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => AnalyticsRepository(),
);

/// 기능이 실제로 쓰이는지 알 수 있는 이벤트 몇 개만 Analytics 에 남깁니다.
///
/// 사용자가 적을 때는 화면·버튼마다 남겨도 판단할 근거가 되지 않아 핵심 동작만 고릅니다.
/// 금액·이름·메모 같은 가계부 내용은 보내지 않습니다.
class AnalyticsRepository {
  /// 사용자가 거래를 저장했습니다.
  void entrySaved(EntryType type, {required bool isEdit}) => _log(
    'entry_saved',
    {'entry_type': type.name, 'mode': isEdit ? 'edit' : 'new'},
  );

  /// 구글로 로그인해 백업을 켰습니다. [restored]는 서버 백업을 불러왔는지입니다.
  void googleConnected({required bool restored}) => _log(
    'google_connected',
    {'backup': restored ? 'restored' : 'uploaded'},
  );

  /// 계정과 서버 백업을 지웠습니다.
  void accountDeleted() => _log('account_deleted', const {});

  void _log(String name, Map<String, Object> parameters) {
    // 테스트나 Firebase 초기화에 실패한 실행에서는 남기지 않습니다.
    if (Firebase.apps.isEmpty) {
      return;
    }
    unawaited(
      FirebaseAnalytics.instance
          .logEvent(name: name, parameters: parameters)
          .catchError((Object _) {}),
    );
  }
}

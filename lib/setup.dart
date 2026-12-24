import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:money_diary/firebase_options.dart';

/// 앱 초기화 및 외부 서비스 설정
///
/// Firebase·Crashlytics 등 앱에서 사용하는 외부 서비스를 초기화합니다.
///
/// ## Firebase 설정
/// Firebase 프로젝트는 `money-diary-8be01` 입니다. 설정 파일(`firebase_options.dart` ·
/// `google-services.json` · `GoogleService-Info.plist`)은 `flutterfire configure` 로 만들고
/// 커밋해 둡니다. 이 값들은 비밀이 아니라 프로젝트를 가리키는 식별자이고, 데이터는 보안
/// 규칙이 지킵니다. Analytics 는 패키지를 넣는 것만으로 화면·세션을 모읍니다.
/// [enableFirebase]가 false면 Firebase를 초기화하지 않습니다.
class AppSetup {
  /// Firebase 활성화 여부
  static const enableFirebase = true;

  /// Firebase 초기화가 실제로 끝났는지 여부
  ///
  /// 초기화에 실패한 상태에서 Crashlytics를 부르면 2차 예외가 나므로, 기록
  /// 계열 호출 앞에서 이 값을 확인합니다.
  static var isFirebaseReady = false;

  /// 앱 초기화
  static Future<void> initialize() async {
    await _initializeFirebase();
  }

  /// Firebase 초기화
  static Future<void> _initializeFirebase() async {
    if (!enableFirebase) {
      if (kDebugMode) {
        print('Firebase가 비활성화되어 있습니다(enableFirebase = false)');
      }
      return;
    }

    try {
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } on FirebaseException catch (error) {
        // iOS는 번들에 GoogleService-Info.plist가 있으면 네이티브가 실행 시점에
        // [DEFAULT] 앱을 먼저 만듭니다. 그 뒤 여기서 같은 이름으로 또 만들려 하면
        // duplicate-app이 되므로, 이미 만들어진 앱을 그대로 씁니다.
        if (error.code != 'duplicate-app') {
          rethrow;
        }
      }
      isFirebaseReady = true;

      // 인터넷이 없을 때의 백업 쓰기를 기기에 모아 두었다가, 앱을 다시 켜도 이어서 올립니다.
      FirebaseDatabase.instance.setPersistenceEnabled(true);

      // 개발 중의 오류가 실제 사용자의 충돌 기록에 섞이지 않게 합니다.
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        !kDebugMode,
      );

      // Crashlytics 설정
      FlutterError.onError = (errorDetails) {
        FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
      };

      // 비동기 에러 처리
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      if (kDebugMode) {
        print('Firebase 초기화 완료');
      }
    } catch (e, stack) {
      if (kDebugMode) {
        print('Firebase 초기화 실패: $e');
        print('Stack trace: $stack');
      }
      rethrow;
    }
  }

  /// Zone 에러 핸들러
  ///
  /// runZonedGuarded의 onError 콜백으로 사용
  static void handleZoneError(Object error, StackTrace stack) {
    if (kDebugMode) {
      print('Uncaught error: $error');
      print('Stack trace: $stack');
    }
    if (!isFirebaseReady) {
      return;
    }
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  }
}

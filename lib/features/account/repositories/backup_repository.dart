import 'package:firebase_database/firebase_database.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/models/ledger_write.dart';

/// 백업 저장소 Provider
final backupRepositoryProvider = Provider<BackupRepository>(
  (ref) => BackupRepository(),
);

/// 구글로 로그인한 사용자의 가계부를 Realtime DB 에 백업합니다. Realtime DB 를 아는 유일한 곳입니다.
///
/// 사용자마다 `users/{uid}` 아래에 이 폰의 상자를 그대로 옮겨 둡니다
/// (`data/{상자}/{키}`). 보안 규칙이 자기 uid 경로만 읽고 쓰게 막습니다.
class BackupRepository {
  DatabaseReference _user(String uid) =>
      FirebaseDatabase.instance.ref('users/$uid');

  /// 바뀐 칸만 서버에 옮깁니다.
  ///
  /// 인터넷이 없으면 Firebase 가 쓰기를 기기에 모아 두었다가 연결되면 올리므로, 끝나기를
  /// 기다리지 않습니다.
  void mirror(String uid, LedgerWrite write) {
    final changes = <String, Object?>{
      for (final MapEntry(key: box, value: keys) in write.delete.entries)
        for (final key in keys) 'data/$box/$key': null,
      for (final MapEntry(key: box, value: rows) in write.put.entries)
        for (final MapEntry(:key, :value) in rows.entries)
          'data/$box/$key': value,
    };
    if (changes.isEmpty) {
      return;
    }
    _user(uid).update({
      ...changes,
      'meta/updatedAt': ServerValue.timestamp,
    }).ignore();
  }

  /// 이 폰의 가계부 전체로 서버의 백업을 바꿉니다.
  Future<void> uploadAll(String uid, Map<String, Map<String, Object?>> boxes) =>
      _user(uid).set({
        'data': boxes,
        'meta': {'updatedAt': ServerValue.timestamp},
      });

  /// 서버의 백업을 모두 지웁니다.
  Future<void> deleteAll(String uid) => _user(uid).remove();

  /// 서버에 백업이 있으면 마지막으로 백업한 때를, 없으면 null 을 돌려줍니다.
  ///
  /// 새 폰에서 불러올지 물을 때 씁니다. 백업 전체를 받지 않으려고 요약 칸만 읽습니다.
  Future<DateTime?> lastBackupAt(String uid) async {
    final updatedAt = (await _user(uid).child('meta/updatedAt').get()).value;
    return updatedAt is int
        ? DateTime.fromMillisecondsSinceEpoch(updatedAt)
        : null;
  }

  /// 서버의 백업을 상자 이름 → (키 → 값) 으로 받습니다.
  Future<Map<String, Map<String, Object?>>> download(String uid) async {
    final data = await _user(uid).child('data').get();
    return {
      for (final box in data.children)
        ?box.key: {
          for (final row in box.children) ?row.key: _plain(row.value),
        },
    };
  }

  /// 서버가 돌려준 값을 문자열 키의 맵·목록으로 바꿉니다.
  static Object? _plain(Object? value) => switch (value) {
    final Map<dynamic, dynamic> map => {
      for (final MapEntry(:key, :value) in map.entries) '$key': _plain(value),
    },
    final List<dynamic> list => [for (final item in list) _plain(item)],
    _ => value,
  };
}

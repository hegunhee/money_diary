/// 가계부를 나눠 담는 상자 이름. 로컬 DB와 서버 백업이 같은 이름을 씁니다.
abstract final class LedgerBoxes {
  static const entries = 'ledger_entries';
  static const assets = 'ledger_assets';
  static const projects = 'ledger_projects';
  static const categories = 'ledger_categories';
  static const assetCategories = 'ledger_asset_categories';
  static const settings = 'ledger_settings';

  /// 줄마다 사용자가 마지막으로 고치거나 지운 때. 키는 [changeKey], 값은
  /// `{at: 밀리초, deleted: 지웠는지}` 입니다. 폰과 백업을 합칠 때 어느 쪽이 최신인지 가립니다.
  ///
  /// 기록이 없는 줄은 이 상자가 생기기 전에 저장했거나 앱이 스스로 만든 것입니다.
  static const changes = 'ledger_changes';

  /// id를 키로 한 줄씩 담는 상자들
  static const List<String> rows = [
    entries,
    assets,
    projects,
    categories,
    assetCategories,
  ];

  /// 백업·복원으로 옮기는 상자들
  static const List<String> backedUp = [...rows, settings, changes];

  static String changeKey(String box, String id) => '$box:$id';
}

/// 설정 상자의 키
abstract final class LedgerSettings {
  static const monthlyBudget = 'monthlyBudget';
  static const initialized = 'initialized';
  static const assetOrder = 'assetOrder';
  static const skippedOccurrences = 'skippedOccurrences';
}

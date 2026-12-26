import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';

/// 로컬 DB에 저장된 가계부 전체
class LedgerBook {
  const LedgerBook({
    this.entries = const [],
    this.assets = const [],
    this.projects = const [],
    this.categories = const [],
    this.assetCategories = const [],
    this.monthlyBudget = 0,
    this.skippedOccurrences = const {},
  });

  final List<LedgerEntry> entries;

  /// 모든 자산. 지워서 숨긴 자산도 지난 거래가 가리키므로 들어 있습니다.
  final List<AssetAccount> assets;

  /// 목록·합계·고르기에 보이는 자산. 지워서 숨긴 자산은 빠집니다.
  List<AssetAccount> get visibleAssets => [
    for (final asset in assets)
      if (!asset.isHidden) asset,
  ];

  final List<Project> projects;

  /// 진행 중인 프로젝트. 보관한 것은 빠집니다.
  List<Project> get activeProjects => [
    for (final project in projects)
      if (!project.isArchived) project,
  ];

  List<Project> get archivedProjects => [
    for (final project in projects)
      if (project.isArchived) project,
  ];

  /// 사용자가 더한 카테고리. 기본 카테고리는 들어 있지 않습니다.
  final List<LedgerCategory> categories;

  /// 사용자가 더한 자산 카테고리. 기본 카테고리는 들어 있지 않습니다.
  final List<AssetCategory> assetCategories;

  /// 한 달 지출 예산(원). 정하지 않았으면 0입니다.
  final int monthlyBudget;

  /// 반복으로 다시 만들지 않을 회차 id. 반복은 이어 가되 그 회차만 지웠을 때 남습니다.
  final Set<String> skippedOccurrences;

  LedgerBook copyWith({
    List<LedgerEntry>? entries,
    List<AssetAccount>? assets,
    List<Project>? projects,
    List<LedgerCategory>? categories,
    List<AssetCategory>? assetCategories,
    int? monthlyBudget,
    Set<String>? skippedOccurrences,
  }) => LedgerBook(
    entries: entries ?? this.entries,
    assets: assets ?? this.assets,
    projects: projects ?? this.projects,
    categories: categories ?? this.categories,
    assetCategories: assetCategories ?? this.assetCategories,
    monthlyBudget: monthlyBudget ?? this.monthlyBudget,
    skippedOccurrences: skippedOccurrences ?? this.skippedOccurrences,
  );

  /// [type]의 거래에서 고를 수 있는 카테고리. 기본 카테고리 뒤에 사용자가 더한 것이 옵니다.
  List<LedgerCategory> categoriesOf(EntryType type) => [
    for (final category in [...LedgerCategory.builtIns, ...categories])
      if (category.type == type) category,
  ];

  /// 자산을 묶어 보는 카테고리. 기본 카테고리 뒤에 사용자가 더한 것이 옵니다.
  ///
  /// 지워진 카테고리에 묶인 자산이 남아 있으면 그 카테고리도 맨 뒤에 둡니다.
  List<AssetCategory> get allAssetCategories {
    final known = [...AssetCategory.builtIns, ...assetCategories];
    return [
      ...known,
      ...{
        for (final asset in visibleAssets)
          if (!known.contains(asset.category)) asset.category,
      },
    ];
  }

  /// 이름이 [name]인 숨긴 자산. 같은 이름으로 새 자산을 만들 때 되살릴지 묻는 데 씁니다.
  AssetAccount? hiddenAssetNamed(String name) {
    for (final asset in assets) {
      if (asset.isHidden && asset.name == name) {
        return asset;
      }
    }
    return null;
  }

  AssetAccount? assetById(String? id) {
    for (final asset in assets) {
      if (asset.id == id) {
        return asset;
      }
    }
    return null;
  }

  Project? projectById(String? id) {
    for (final project in projects) {
      if (project.id == id) {
        return project;
      }
    }
    return null;
  }
}

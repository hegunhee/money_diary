import 'package:money_diary/shared/models/asset_account.dart';

/// 자산을 묶어 보는 카테고리
///
/// 기본 카테고리는 [AssetKind]마다 하나씩이고 이름을 번역 파일에서 읽습니다. 사용자가 더한
/// 카테고리는 [customName]에 이름을 들고, 성격([kind])은 기본 종류 하나를 따라 아이콘과
/// 순자산에 더할지를 정합니다. 같은 [id]면 같은 카테고리입니다.
class AssetCategory {
  const AssetCategory({
    required this.id,
    required this.kind,
    this.customName,
  });

  factory AssetCategory.of(AssetKind kind) =>
      AssetCategory(id: kind.name, kind: kind);

  factory AssetCategory.fromJson(Map<String, dynamic> json) => AssetCategory(
    id: json['id'] as String,
    kind: AssetKind.values.byName(json['kind'] as String),
    customName: json['name'] as String?,
  );

  final String id;

  /// 이 카테고리의 자산이 따르는 기본 종류
  final AssetKind kind;

  /// 사용자가 더한 카테고리의 이름. 기본 카테고리는 null입니다.
  final String? customName;

  bool get isCustom => customName != null;

  /// 기본 카테고리. 종류 순서대로입니다.
  static final List<AssetCategory> builtIns = [
    for (final kind in AssetKind.values) AssetCategory.of(kind),
  ];

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'name': customName,
  };

  @override
  bool operator ==(Object other) => other is AssetCategory && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

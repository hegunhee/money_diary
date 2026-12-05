import 'package:money_diary/shared/models/asset_category.dart';

/// 자산의 종류
enum AssetKind {
  /// 보통예금
  bank,

  /// 투자·청약
  investment,

  /// 현금
  cash,

  /// 신용카드
  creditCard,

  /// 간편결제
  pay
  ;

  /// 순자산에 더하는 자산인지 여부. 카드·간편결제는 결제 수단이라 더하지 않습니다.
  bool get countsTowardNetWorth =>
      this == bank || this == investment || this == cash;
}

/// 계좌·카드·현금 같은 자산 하나
class AssetAccount {
  const AssetAccount({
    required this.id,
    required this.name,
    required this.kind,
    required this.balance,
    this.monthlyBudget = 0,
    this.customCategory,
  });

  factory AssetAccount.fromJson(Map<String, dynamic> json) {
    final kind = AssetKind.values.byName(json['kind'] as String);
    final categoryId = json['categoryId'] as String?;
    return AssetAccount(
      id: json['id'] as String,
      name: json['name'] as String,
      kind: kind,
      balance: json['balance'] as int,
      monthlyBudget: json['monthlyBudget'] as int? ?? 0,
      // 카테고리가 나중에 지워져도 자산에는 이름이 남아 그대로 묶여 보입니다.
      customCategory: categoryId == null
          ? null
          : AssetCategory(
              id: categoryId,
              kind: kind,
              customName: json['categoryName'] as String? ?? categoryId,
            ),
    );
  }

  final String id;

  final String name;

  final AssetKind kind;

  /// 잔액(원). 신용카드·간편결제는 결제 예정 금액입니다.
  final int balance;

  /// 이 자산으로 한 달에 쓸 지출 예산(원). 정하지 않았으면 0입니다.
  final int monthlyBudget;

  /// 사용자가 더한 카테고리. null이면 [kind]의 기본 카테고리에 묶입니다.
  final AssetCategory? customCategory;

  AssetCategory get category => customCategory ?? AssetCategory.of(kind);

  AssetAccount withBalance(int balance) => AssetAccount(
    id: id,
    name: name,
    kind: kind,
    balance: balance,
    monthlyBudget: monthlyBudget,
    customCategory: customCategory,
  );

  AssetAccount withMonthlyBudget(int monthlyBudget) => AssetAccount(
    id: id,
    name: name,
    kind: kind,
    balance: balance,
    monthlyBudget: monthlyBudget,
    customCategory: customCategory,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'balance': balance,
    'monthlyBudget': monthlyBudget,
    'categoryId': customCategory?.id,
    'categoryName': customCategory?.customName,
  };
}

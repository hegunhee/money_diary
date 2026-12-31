# 아키텍처

포켓가계부의 큰 구조를 적은 지도입니다. "X 를 하는 코드는 어디 있나?"와 "지금 보는 이 파일은
무엇을 하나?"에 답하는 것이 목적이라, 자주 바뀌지 않는 것만 적습니다. 동작의 자세한 내용은
이름을 적어 둔 파일의 dartdoc 에 있습니다. 파일·타입 이름은 링크 대신 이름으로 적었으니 편집기의
파일·심볼 검색으로 찾으세요.

코딩 규약은 [CLAUDE.md](CLAUDE.md), 첫 안내는 [AGENTS.md](AGENTS.md), 지난 실수는
[mistakes.md](mistakes.md) 에 있습니다.

## 한눈에

사용자가 적은 거래(수입·지출·이체)를 기기에 저장하고, 그 거래로 자산 잔액·한 달 현황·분석을
보여 주는 Flutter 앱입니다. **원본은 기기의 Hive 입니다.** 저장된 가계부 하나(`LedgerBook`)가 앱의 유일한
원본 상태이고, 화면에 보이는 합계·비율·묶음은 모두 그 가계부에서 그때그때 계산합니다.

```
Screen ──watch──▶ ledgerProvider(LedgerController) ──▶ LedgerRepository ──▶ Hive 상자
   │                     │
   └── 계산은 shared/util 의 순수 함수(totalsOf · applyEntry …)
```

구글로 로그인한 사용자는 저장할 때마다 바뀐 칸만 Realtime DB `users/{uid}/data/{상자}/{키}` 로
따라 올립니다(`LedgerRepository.onWrite` → `backupOnWrite` → `BackupRepository.mirror`). 게스트는
기기에만 저장합니다. 읽기는 언제나 Hive 에서 하고, 백업을 내려받는 것은 구글로
로그인할 때뿐입니다. 이때 폰과 백업을 줄마다 합치고(`ledger_merge.dart`), 어느 쪽이 최신인지 모르는
충돌이 있을 때만 사용자에게 묻습니다(`AccountController.connectGoogle`). 최신인지는 고치거나 지운 때를 남기는
`ledger_changes` 상자로 가립니다(`LedgerRepository._commit`).

## 코드 지도

### `lib/main.dart` · `lib/setup.dart`

앱 시작. 바인딩·`Hive`·`EasyLocalization` 을 초기화하고 `ProviderScope` 로 `MyApp` 을 띄웁니다.
외부 서비스(Firebase Analytics · Crashlytics · Auth · Realtime Database)는 `AppSetup` 에 있습니다. 프로젝트는
`money-diary-8be01` 이고 설정 파일은 커밋돼 있습니다. Analytics 는 기본 수집에 더해 `AnalyticsRepository` 의 이벤트 셋(거래 저장 · 구글 연결 · 계정 삭제)만 남기고, 가계부 내용은 보내지 않습니다. 자세한 건 `lib/main.dart` 와 `lib/setup.dart` 의 dartdoc 참고.

### `lib/core/themes/`

디자인 토큰과 `ThemeData`. 원시 색은 `app_palette.dart`, 의미 색(`AppColors`, 라이트·다크)은
`app_colors.dart`, 글자는 `app_typography.dart`, 간격·모서리는 `app_spacing.dart`, 폭·터치 영역은
`app_layout.dart`, 테마 조립은 `app_theme.dart`. 값의 기준은 `docs/design/DESIGN.md`.

### `lib/shared/`

여러 feature 가 함께 쓰는 것.

- `models/` — 저장되는 모델. 가계부 전체 `LedgerBook`, 거래 `LedgerEntry`(`EntryType` ·
  `RecurrenceInterval`), 자산 `AssetAccount`, 카테고리 `LedgerCategory` · `AssetCategory`,
  프로젝트 `Project`. 모두 `toJson` / `fromJson` 으로 직렬화합니다.
- `repositories/ledger_repository.dart` — `LedgerRepository`. 가계부 상자를 읽고 쓰는 유일한 곳. 상자 이름은
  `models/ledger_boxes.dart` 에 있습니다.
- `controllers/` — `ledgerProvider`(`LedgerController`, 가계부 읽기와 모든 쓰기),
  `selectedMonthProvider` · `todayProvider`(`today_controller.dart`).
- `util/` — 순수 함수. 합계·묶음·잔액 반영·반복 거래 회차는 `ledger_calculator.dart`, 검색은 `entry_search.dart`, 폰과 백업 합치기는
  `ledger_merge.dart`, 거래 입력에서 고를 수 있는 것과 입력 검사, 저장할 거래 만들기는 `entry_form.dart`, 표기는
  `ledger_labels.dart` · `won_format.dart`, 금액 입력은 `won_input.dart`, Hive·서버 값의 모양 맞추기는 `plain_value.dart`.
- `widgets/` — 공용 UI. `App` 접두사가 붙은 것이 기반 위젯(`AppFillButton` · `AppTapRow` ·
  `AppPressScale` · `AppErrorView` · `showAppSheet` …)이고, 나머지는 여러 화면이 쓰는 가계부 위젯
  (`LedgerEntryRow` · `DailyLedgerSection` · `MonthSelector` …).

### `lib/features/`

화면 단위. 각 폴더는 필요한 만큼만 `models/ · repositories/ · controllers/ · screens/ · widgets/` 를 둡니다.

| 폴더 | 하는 일 | 시작 파일 |
|---|---|---|
| `main` | 하단 탭 뼈대(홈 · 자산 · 분석)와 고른 탭(`mainTabProvider`), 뒤로 가기, 앱 복귀 처리 | `main_screen.dart` |
| `home` | 고른 달의 현황, 남은 정기 거래, 프로젝트 카드, 그 달의 거래 | `home_screen.dart` |
| `entry` | 거래 입력·고치기(지출 · 수입 · 이체) | `entry_screen.dart` |
| `report` | 월간 분석(카테고리 · 자산 · 프로젝트별 몫)과 몫별 거래 | `report_screen.dart` · `share_entries_screen.dart` |
| `assets` | 한 달 예산과 자산 목록 관리 | `assets_screen.dart` |
| `projects` | 프로젝트 더하기·고치기·보관 | `projects_screen.dart` |
| `account` | 첫 실행의 시작 화면(구글 · 게스트), 설정의 계정 카드, 구글 연결과 백업(`AccountController` · `BackupRepository`) | `account_gate.dart` · `settings_screen.dart` |
| `search` | 모든 달의 거래를 이름·메모·카테고리·자산·금액으로 찾기 (홈의 검색 버튼) | `search_screen.dart` |

### `test/`

- `test/helpers/pump_app.dart` — 화면 테스트의 출발점. `FakeLedgerRepository` 와 고정한 날짜
  (`designToday`)로 앱을 띄웁니다. 시안의 예시 가계부는 `test/helpers/sample_ledger.dart`.
- `test/shared/` — 계산과 저장소. `test/features/` — 화면 동작.
- `test/architecture/state_allowlist_test.dart` · `test/translations_parity_test.dart` — 규약 검사.

## 경계와 불변 조건

- **의존은 `features → shared → core` 한 방향.** `core` 는 앱의 다른 코드를 모르고, `shared` 는
  `features` 를 모릅니다. feature 끼리는 다른 feature 의 `screens/` 만 가져다 씁니다(화면을 열거나
  `main` 이 탭에 넣기 위해). 여러 feature 가 같은 위젯·모델을 쓰게 되면 `shared/` 로 옮깁니다.
- **화면과 위젯은 저장소를 직접 부르지 않습니다.** 저장 순서와 Analytics 기록은 컨트롤러에, 계산과 규칙은
  `shared/util/` 의 순수 함수에 둡니다. 화면은 입력을 넘기고 묻고 결과를 보여 주기만 합니다.
- **Hive 는 저장소 안에만 있습니다.** 가계부는 `LedgerRepository`, 게스트를 골랐는지는
  `AccountRepository` 가 다룹니다. 컨트롤러와 화면은 모델만 다루므로 테스트는 저장소만 바꿔
  끼우면 됩니다.
- **가계부 쓰기는 `LedgerController` 메서드로만.** 거래를 더하고·고치고·지울 때 자산 잔액을 같은
  자리에서 함께 고쳐 저장합니다(`applyEntry` · `revertEntry`). 화면이 잔액을 직접 고치지 않습니다.
- **계산은 화면에 없습니다.** 합계·비율·묶음은 `lib/shared/util/` 의 순수 함수가 하고 화면은
  결과만 씁니다.
- **이체는 수입·지출이 아닙니다.** 잔액만 옮기고, 합계·통계·분석에는 넣지 않습니다.
- **감싸는 상태 클래스가 없습니다.** 컨트롤러 상태는 모델 그대로이고, 화면에서만 쓰는 값은 훅에
  둡니다. 예외는 `state_allowlist.txt` 에만 있습니다.
- **서버는 백업용 Realtime DB 하나입니다.** 화면은 언제나 Hive 를 읽고, 네트워크가 없어도 그대로 씁니다.
  올리지 못한 백업은 Firebase 가 기기에 모아 뒀다가 연결되면 올립니다. 보안 규칙은 `database.rules.json`
  (본인 `uid` 경로만) — 바꾸면 `firebase deploy --only database` 로 올립니다. 네트워크 계층(`dio` 등)은 없습니다.
- **라우터 패키지가 없습니다.** 탭 전환은 `mainTabProvider` 값을 바꾸는 것이고, 위에 쌓는 화면은
  `Navigator` 와 각 화면의 `static route(...)` 로 엽니다.
- **지난 기록은 지워지지 않게 합니다.** 거래에는 카테고리 이름을 함께 저장하고, 거래에 쓰인 자산은
  지우는 대신 숨깁니다(`AssetAccount.isHidden`). 프로젝트를 지우면 거래의 태그만 뗍니다.
- **예전에 저장한 값도 읽습니다.** 모델에 칸을 더하면 `fromJson` 에 없을 때의 기본값을 둡니다.

## 여러 곳에 걸친 것

### 날짜와 반복 거래

오늘은 `todayProvider` 하나에서만 읽습니다(테스트가 날짜를 고정하는 곳). 반복 거래는 저장할 때
만들지 않고, 가계부를 읽을 때·거래를 저장할 때·앱으로 돌아올 때 밀린 회차를 한꺼번에 등록합니다.
자세한 건 `LedgerController` 의 `_withDueRecurring` 과 `ledger_calculator.dart` 의
`dueRecurringEntries` 참고.

같은 시리즈의 회차는 id 로 묶습니다(`recurringSeriesId`). 반복이 끝나는 때(`recurrenceCount` ·
`recurrenceEndDate`)는 시리즈의 모든 회차에 같은 값으로 적고, 둘 다 없으면 계속 이어집니다. 회차를
지울 때의 범위는 `EntryDeleteChoice` 이고, 이 회차만 지우면 `skippedOccurrences` 에 남겨 다시 만들지
않습니다. 지워서 끝낸 반복은 백업과 합칠 때도 되살아나지 않습니다(`ledger_merge.dart`).

### 다국어

easy_localization. 번역은 `assets/translations/ko.json` · `en.json`, 기본·fallback 은 `ko`.
기본 카테고리·자산 종류의 이름도 번역 파일에 있습니다(`ledger_labels.dart`).

### 디자인과 피드백

색·글자·간격은 `lib/core/themes/` 토큰으로만 씁니다. 불러오기 실패와 다시 시도는 `AppErrorView`,
입력 오류는 `InlineErrorText` 로 작업 영역 안에 보이고, 스낵바는 기본으로 쓰지 않습니다.

### 오류와 시작 실패

`main()` 은 `runZonedGuarded` 로 감싸고, 외부 서비스 초기화가 실패해도 기록만 하고 앱을
띄웁니다(`runApp` 앞의 예외는 흰 화면을 만듭니다). 자세한 건 `lib/main.dart` 참고.

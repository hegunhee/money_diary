# 지난 실수 (past mistakes)

같은 실수를 되풀이하지 않도록, 이 저장소에서 실제로 있었던 일과 지금의 규칙을 적습니다.
새 실수가 나오면 해당 묶음의 표에 한 줄을 더합니다.

- 커밋·코드·워크플로로 확인되는 일만 적습니다. 추측이나 다른 앱에서 겪은 일은 넣지 않습니다.
- 날짜는 고친 커밋의 날짜(`MM-DD`)이고, 근거 커밋을 괄호로 붙입니다.
- 규칙의 원문은 [CLAUDE.md](CLAUDE.md), 구조는 [ARCHITECTURE.md](ARCHITECTURE.md), 첫 안내는 [AGENTS.md](AGENTS.md).

---

### 빌드와 CI

| 날짜 | 있었던 일 | 지금의 규칙 |
|---|---|---|
| 05-19 | `.fvmrc` 는 3.41.9 로 올렸는데 워크플로 네 개는 3.38.8 에 남아 로컬과 CI 의 Flutter 버전이 달라짐(`a1640ca`). 앞서 02-01 에도 같은 이유로 워크플로 버전만 따로 고침(`369a045`) | Flutter 버전을 올릴 땐 `.fvmrc` 와 `.github/workflows/` 네 파일의 `flutter-version` 을 한 커밋에서 함께 고침 |
| 10-11 | 포맷 CI 가 PR 을 머지할 때마다 실패함. PR 브랜치를 이름으로 체크아웃해 포맷한 뒤 자동 커밋하는 방식이라, 머지하며 브랜치를 지우면 체크아웃할 브랜치가 없었음(`66767de`) | 포맷 CI 는 푸시된 커밋을 검사만 하고 대신 커밋하지 않음. 실패하면 로컬에서 포맷해 다시 푸시 |
| 12-04 | 러너의 기본 Java 가 25 로 바뀌자 Gradle 8.14 가 버전을 읽지 못해 Android 빌드가 'Gradle 설정' 단계에서 실패함(`76cd31c`) | `build-test.yml` 은 앱이 맞춰 둔 Java 17 을 설치해 씀. 러너 기본값에 기대지 않음 |
| 10-18 | iOS `Podfile.lock` 이 지금 쓰는 `firebase_core` 4.15.0 이 요구하는 Firebase 12.19.0 보다 낮게 남아 있었음(`b07e1ae`) | Firebase 패키지를 올리면 iOS Pod 버전(`Podfile.lock`)도 같은 PR 에서 맞춤 |
| 05-19 | FVM 환경에서 Marionette MCP 를 띄우면 FVM 의 `cli_completion._resolveHome()` 이 HOME 을 못 찾아 NPE 로 멈춤(`4f927a1`) | `.mcp.json` 의 marionette 항목에 `env.HOME` 을 넣음. 절차는 `.claude/skills/marionette-mcp-fvm` 스킬 |

### 화면과 레이아웃

| 날짜 | 있었던 일 | 지금의 규칙 |
|---|---|---|
| 10-11 | 이체를 고르면 입력 화면이 오류로 멈춤. 카테고리가 없는 이체에서 빈 카테고리 목록의 첫 항목을 읽었음(`23d7efa`) | 이체는 카테고리가 없음. 목록의 첫 항목을 읽기 전에 비었는지 먼저 확인함(`categories.isEmpty ? null : …`). 회귀 테스트 `test/features/transfer_test.dart` |
| 10-11 | 진행 바가 가운데 정렬 부모 안에서 줄어들어 비율이 안 보였음(`dfd738a`) | `AppProgressBar` 는 폭을 `double.infinity` 로 채움. 부모 정렬에 폭을 맡기지 않음 |
| 10-18 | 홈의 총 수입·총 지출을 눌러 다른 탭으로 옮긴 뒤 뒤로 가기를 누르면 앱이 닫힘(`700ddea`) | `MainScreen` 의 `PopScope` 가 홈이 아닌 탭에서는 닫지 않고 홈 탭으로 돌림 |
| 12-06 | 큰 금액·긴 이름·큰 글씨에서 날짜 머리줄, 거래 줄, 이번 달 현황, 예산 줄, 순자산, 남은 정기 거래, 입력 종류 탭의 글자가 화면 밖으로 넘침(`9343f7f`) | 금액·배지는 줄의 일부만 쓰고 이름 자리를 남김. 길어지면 줄을 넘기거나 줄여 맞춤. 회귀 테스트는 좁은 폭(`physicalSize` 393)에 큰 금액을 넣어 확인(`share_entries_screen_test.dart`) |

### 데이터 정합성

| 날짜 | 있었던 일 | 지금의 규칙 |
|---|---|---|
| 10-11 | 개발 빌드가 첫 실행 때 시안의 예시 가계부(거래·자산)를 로컬 DB 에 채웠음(`51d6fdd`) | 앱은 잔액 0원인 현금 자산 하나로 시작. 예시 가계부는 테스트 전용(`test/helpers/sample_ledger.dart`) |

# AGENTS.md

AI 에이전트(Claude Code · Codex 등)가 이 저장소에서 일할 때 먼저 읽는 안내입니다. 여기에는
일을 시작하는 데 필요한 것만 추리고, 규칙의 원문은 다른 문서에 둡니다.

| 문서 | 내용 |
|---|---|
| [CLAUDE.md](CLAUDE.md) | 코딩 규약의 원문(Provider · 디자인 시스템 · 네이밍 · 모델 · 금지 · 테스트 · 커밋·PR) |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 앱 구조 — 레이어, 상태관리, 로컬 저장, 화면 이동, 주요 흐름 |
| [mistakes.md](mistakes.md) | 이 저장소에서 실제로 있었던 실수와 지금의 규칙 |
| [README.md](README.md) | 실행 방법과 환경 설정 링크 |
| [docs/design/DESIGN.md](docs/design/DESIGN.md) · `docs/design/screens/` | 디자인 기준과 화면별 시안 |

이 문서와 CLAUDE.md 가 어긋나면 CLAUDE.md 를 따르고, 어긋난 곳을 고칩니다.

## 프로젝트 한눈에

**포켓가계부(Pocket Ledger)** — 수입·지출·이체를 기록하는 가계부 앱(iOS · Android).

- Flutter 단일 모듈, 패키지 이름 `money_diary`, 엔트리포인트 `lib/main.dart` 하나.
- **서버 없음.** 모든 데이터는 기기의 로컬 DB(hive_ce)에 저장합니다.
- 상태관리 Riverpod 3 + flutter_hooks(`HookConsumerWidget`), 다국어 easy_localization(`ko` 기본 · `en`).
- Firebase 는 아직 연결하지 않았습니다(`lib/setup.dart` 의 `enableFirebase = false`).
- 문서·주석은 모두 **한국어**로 씁니다.

## 명령 (FVM 사용)

Flutter 버전은 **3.41.9** 이고 로컬은 반드시 FVM 으로 돌립니다(`.fvmrc`). 맨 `flutter` 를
쓰면 다른 SDK 버전으로 돌 수 있습니다.

```bash
fvm install                       # .fvmrc 버전 설치
fvm flutter pub get               # 의존성
fvm flutter run                   # 실행
fvm flutter analyze               # 정적 분석 (CI: --no-fatal-infos)
fvm flutter test                  # 테스트
fvm flutter build apk             # Android 빌드 (CI 빌드 테스트와 같음)
fvm flutter pub add <package>     # 패키지 추가 — pubspec.yaml 직접 수정 금지
```

### 커밋 전 검증

```bash
fvm flutter analyze
fvm flutter test
git ls-files '*.dart' | xargs fvm dart format --output=none --set-exit-if-changed
```

- `dart format` 은 `flutter pub get` 뒤에, 바꾼 파일만 돌립니다.
- 푸시하면 CI 네 가지(포맷 · 린트 · 유닛 테스트 · Android 빌드)가 돕니다. 포맷 검사는 고쳐서
  대신 커밋해 주지 않으니 로컬에서 고쳐 다시 푸시합니다. 표는 [CLAUDE.md](CLAUDE.md#ci-githubworkflows).
- Flutter 버전을 올릴 땐 `.fvmrc` 와 `.github/workflows/` 네 파일의 `flutter-version` 을 함께 고칩니다.

## 폴더 구조

```
lib/
├── main.dart · setup.dart   # 시작점 · 외부 서비스(Firebase) 초기화
├── core/themes/             # 색·글자·간격·레이아웃 토큰과 ThemeData
├── shared/                  # 여러 feature 가 쓰는 모델·저장소·컨트롤러·계산·위젯
└── features/<feature>/      # main · home · entry · report · projects · assets
test/
├── architecture/            # *State 허가 목록 검사
├── features/                # 화면 테스트
├── shared/                  # 계산·저장소 테스트
└── helpers/                 # pumpApp · FakeLedgerRepository · 시안 예시 가계부
```

의존은 `features → shared → core` 한 방향입니다. 자세한 설명은 [ARCHITECTURE.md](ARCHITECTURE.md).

## 코딩 규칙 요약

원문과 예외는 [CLAUDE.md](CLAUDE.md) 에 있습니다. 자주 걸리는 것만 추립니다.

- 컨트롤러 상태는 **모델 그대로**(`LedgerBook` 등). 감싸는 State 클래스·record 묶음 금지.
  꼭 필요하면 `state_allowlist.txt` 에 이유와 함께 올립니다(`test/architecture/state_allowlist_test.dart` 가 검사).
- 화면에서만 쓰는 값은 훅(`useState` …). `setState` · `StatefulWidget` · `StateNotifierProvider` · `provider` 패키지 금지.
- 색은 `context.colors`, 글자는 `AppTypography`, 간격은 `AppSpacing`/`AppRadius`. hex·`fontSize`·문자열 하드코딩 금지.
- 문자열은 `'feature.component.text'.tr()`. 키를 더하면 `assets/translations/ko.json` · `en.json` 양쪽에.
- 금액은 원 단위 `int`. 합계·비율 계산은 `lib/shared/util/` 의 순수 함수에. **이체는 수입·지출 합계와 통계에 넣지 않습니다.**
- 저장 실패는 스낵바가 아니라 작업 영역 안(`AppErrorView` · `InlineErrorText`). 삭제는 확인 창을 거칩니다.
- 테스트는 막는 회귀를 한 문장으로 말할 수 있을 때만 더합니다. 화면 테스트는
  `test/helpers/pump_app.dart` 의 `FakeLedgerRepository` 와 고정한 `todayProvider` 로 돌립니다.
- 변경을 서술하는 주석(`// X 제거`, `// 이전엔…`)을 남기지 않습니다.

## 브랜치 · 커밋 · PR

- `main` 에서 바로 작업하지 않고 브랜치를 만듭니다. 이름은 `타입/짧은-설명`
  (예: `feat/assets-tab`, `fix/text-overflow`, `docs/readme-format-check`).
- 커밋·PR 제목은 **`타입: 한국어 문장`** (`feat` · `fix` · `refactor` · `docs` · `test` · `chore`).
  템플릿은 `.gitmessage`. 한 PR 에는 한 타입만 담습니다.
- PR 은 Ready 상태로 올리고, linear 히스토리를 유지해 Rebase-and-merge 가 되게 합니다.
- PR 에는 **`N일차` 라벨**을 붙입니다. 2026-10-11(KST)이 1일차이고 작업하지 않은 날도 셉니다.
  라벨이 없으면 `gh label create "N일차" --color 0E8A16 --description "프로젝트 N일차 (YYYY-MM-DD)"` 로 먼저 만듭니다.

## 일을 마치기 전에

- 위 검증 세 가지를 통과시킵니다.
- 같은 실수가 다시 나올 만한 일을 겪었으면 [mistakes.md](mistakes.md) 에 한 줄을 더합니다.
- 구조가 바뀌었으면(feature 추가·삭제, 저장 상자 추가, 화면 이동 방식 변경) [ARCHITECTURE.md](ARCHITECTURE.md) 를 함께 고칩니다.

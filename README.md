# 포켓가계부 (Pocket Ledger)

수입·지출·이체를 기록하는 가계부 Flutter 앱(iOS · Android)입니다. 기기의 로컬
DB에 저장하고, 구글로 로그인하면 Firebase Realtime Database 에 자동 백업합니다(게스트는 기기에만).

- Flutter 3.41.9 — 로컬은 FVM(`.fvmrc`), CI는 워크플로의 `flutter-version`
- 상태관리 Riverpod 3 + flutter_hooks (`HookConsumerWidget`)
- 다국어 easy_localization (`ko` 기본 · `en`)

내부 구조·디자인 시스템은 [ARCHITECTURE.md](ARCHITECTURE.md), 코딩 규약은
[CLAUDE.md](CLAUDE.md), 디자인 시안은 [docs/design/](docs/design/)을 보세요.

## 실행

```bash
fvm install                 # .fvmrc 버전 설치
fvm flutter pub get
fvm flutter run
```

## 자주 쓰는 명령

```bash
fvm flutter analyze                 # 정적 분석
fvm flutter test                    # 테스트
fvm dart format .                   # 포맷
fvm flutter pub add <package>       # 패키지 추가 (pubspec 직접 수정 금지)
fvm flutter build apk               # Android 빌드
```

## 환경 설정

- Flutter·FVM 설치: [docs/setup/FLUTTER_SETUP.md](docs/setup/FLUTTER_SETUP.md)
  ([Windows](docs/setup/FLUTTER_SETUP_WINDOWS.md) · [macOS](docs/setup/FLUTTER_SETUP_MACOS.md) ·
  [FVM](docs/setup/FLUTTER_SETUP_FVM.md) · [문제 해결](docs/setup/FLUTTER_TROUBLESHOOTING.md))
- Firebase: 프로젝트 `money-diary-8be01` 에 연결돼 있습니다(Analytics · Crashlytics · Auth · Realtime Database). 설정 파일은 커밋돼 있어 따로 받을 필요가 없습니다.
  다른 프로젝트로 다시 연결하는 방법은 [docs/setup/FIREBASE_SETUP.md](docs/setup/FIREBASE_SETUP.md).
- Claude Code MCP: [docs/setup/CLAUDE_CODE_MCP_SETUP.md](docs/setup/CLAUDE_CODE_MCP_SETUP.md)

## 안드로이드 배포

- 버전 이름은 `pubspec.yaml` 의 `version` 입니다. 버전을 올릴 때 릴리즈 노트
  `distribution/whatsnew/whatsnew-ko-KR`(500자 이내)도 함께 갱신합니다.
- `main` 에 머지한 뒤 `git tag v1.1.0 && git push origin v1.1.0` 하면 `.github/workflows/play-release.yml` 이
  AAB 를 빌드해 Play **프로덕션** 트랙에 전체 출시로 올립니다. 빌드 번호는 워크플로가 정합니다.
- 다른 트랙(`internal` · `alpha` · `beta`)에 올리거나 일부 사용자에게만 먼저 낼 때는 태그 대신 수동으로 실행합니다.
  `userFraction` 을 비우면 전체 출시입니다.

  ```bash
  gh workflow run play-release.yml --ref main -f track=production -f userFraction=0.1
  ```

- 서명은 업로드 키로 합니다. 로컬은 `android/key.properties`(커밋하지 않음)가 있으면 그 키를, 없으면 debug 키를 씁니다.
  CI 는 저장소 시크릿 `ANDROID_KEYSTORE_BASE64` · `ANDROID_KEYSTORE_PASSWORD` · `PLAY_SERVICE_ACCOUNT_JSON` 을 씁니다.
- 구글 로그인은 서명 지문이 Firebase 에 등록돼 있어야 됩니다. 업로드 키와 Play 앱 서명 키의 SHA-1·SHA-256 을
  `firebase apps:android:sha:create` 로 등록합니다.

## 라이선스

- 코드: MIT ([LICENSE.txt](LICENSE.txt))
- 폰트 Pretendard: SIL Open Font License 1.1 ([assets/fonts/OFL.txt](assets/fonts/OFL.txt))

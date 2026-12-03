# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · **한국어** · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> 이 문서는 영어 [README](../../README.md)를 번역한 것입니다. 내용이 다르면 영어판을 따릅니다.

Tidemark는 AI 코딩 도우미의 사용량을 보여 주는 macOS 메뉴 막대 앱입니다. 사용한 토큰과 API 가격 기준 예상 비용, 남은 구독 한도, 그리고 어떤 세션이 실행 중인지, 승인을 기다리는지, 응답을 마쳤는지 한눈에 볼 수 있습니다. **Claude Code**, **Codex**, **Antigravity**를 지원하며, 모든 데이터는 Mac에 이미 있는 파일과 도구에서 읽습니다.

<p align="center">
  <img src="../screenshots/ko-light.png" width="360" alt="라이트 모드의 Tidemark, 오늘 보기">
  &nbsp;
  <img src="../screenshots/ko-dark.png" width="360" alt="다크 모드의 Tidemark, 7일 보기">
</p>

## 기능

- **토큰 사용량**: 오늘, 최근 7일, 최근 30일 사용량을 입력, 출력, 캐시 쓰기, 캐시 읽기로 나누어 보여 주고 API 정가로 비용을 추정합니다. "오늘"에서는 도구별 비중을, "7일"과 "30일"에서는 도구별로 색을 나눈 일별 막대그래프를 보여 줍니다.
- **구독 한도**: Claude Code, Codex, Antigravity의 5시간 한도와 주간 한도의 남은 비율과 초기화까지 남은 시간. 20% 미만이 되면 주황색으로 바뀝니다.
- **세션**: Claude Code와 Codex의 병렬 세션. 승인이 필요하거나 실패한 세션이 맨 위에 오며, 세션별 오늘 사용한 토큰도 표시합니다. Codex 세션을 누르면 바로 열리고, Claude Code 세션을 누르면 `claude --resume` 명령이 복사됩니다.
- **완료 소리와 알림**: 응답이 끝나면 소리가 납니다(유리, 핑, 팝, 히어로, 잠수함 중 선택 또는 끄기). macOS 알림도 받을 수 있습니다.
- **라이트와 다크** 모드: 시스템 설정을 따르거나 하나로 고정할 수 있습니다.
- **10개 언어**: English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **로컬 전용**: 서버가 없고 어떤 데이터도 외부로 보내지 않습니다.

## 요구 사항

- macOS 14 Sonoma 이상, Apple 실리콘 또는 Intel
- Swift 5.10 이상이 포함된 Xcode Command Line Tools (`xcode-select --install`). 전체 Xcode는 필요 없습니다.
- Claude Code, Codex, Antigravity 중 하나 이상

## 설치

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

스크립트가 소스에서 앱을 빌드해 `/Applications`(쓰기 권한이 없으면 `~/Applications`)에 복사하고, Claude Code와 Codex hooks를 연결한 뒤 Tidemark를 실행합니다. 메뉴 막대에서 물결 아이콘을 찾으세요.

옵션:

| 옵션 | 효과 |
| --- | --- |
| `--dest DIR` | `/Applications`가 아닌 다른 위치에 설치 |
| `--no-hooks` | Claude Code와 Codex 설정을 건드리지 않습니다. 토큰 사용량과 Antigravity는 동작하지만, 세션 목록과 Claude 상태 표시줄의 한도는 표시되지 않습니다. |

나중에 업데이트하려면 `git pull` 후 `./scripts/install.sh`를 다시 실행하세요.

### 설치 후

1. **Claude Code와 Codex를 다시 시작**해 hooks를 불러오게 합니다. Codex에서는 `/hooks`를 열고 요청이 나오면 Tidemark 핸들러를 신뢰하세요.
2. **알림 켜기**(선택): 패널 오른쪽 위의 종 아이콘을 누르고 macOS 요청에서 허용합니다.
3. **언어, 화면 모드, 완료 소리 선택**: 톱니바퀴 메뉴에서 설정합니다.

Tidemark는 처음 실행할 때 로그인 항목에 자신을 추가합니다. 톱니바퀴 메뉴에서 끌 수 있습니다.

## 읽는 데이터

| | 토큰 | 구독 한도 | 세션 |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | 상태 표시줄의 `rate_limits`, 없으면 `claude`의 `/usage` | hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server`의 `account/rateLimits/read` | hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Antigravity의 데스크톱 앱, IDE, VS Code 확장 프로그램은 같은 `agy` 백엔드를 쓰므로 세 가지 모두 집계됩니다. 각 대화는 열었던 폴더의 프로젝트로 분류됩니다(Antigravity의 `conversation_summaries.db`에서 읽음). `~/.gemini/tmp`에 있는 예전 Gemini CLI 대화도 집계합니다.
- 대화 기록은 30초마다 증분으로 읽고 요약을 `usage-index.json`에 저장합니다. 첫 스캔 이후에는 새 줄만 읽습니다. 최근 62일을 보관합니다.
- 같은 응답이 기록에 여러 번 나와도 한 번만 셉니다.
- hooks는 세션 ID, 프로젝트 폴더, 이벤트 이름, 상태, 시간만 저장하며 프롬프트나 응답은 저장하지 않습니다.
- 한도를 읽어도 한도가 소모되지 않습니다. `agy usage`와 `/usage`는 조회만 합니다.

Tidemark의 모든 데이터는 `~/Library/Application Support/Tidemark`에 있으며 톱니바퀴 메뉴에서 열 수 있습니다.

## 설정

**가격**: 비용은 Anthropic과 Google Gemini API 정가 기준 추정치이며, 구독 요금과는 다릅니다. Codex 모델은 내장 가격이 없어 "가격 없음"으로 표시됩니다. 가격을 추가하거나 바꾸려면 데이터 폴더에 `pricing.json`을 두세요(100만 토큰당 미국 달러):

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**프로젝트 단위 hooks**: 한 프로젝트에서만 써 보려면:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

`configure.py`의 다른 옵션:

- `--provider claude` 또는 `--provider codex`: 하나만 연결합니다.
- `--app PATH`: 다른 위치에 있는 앱을 지정합니다.
- `disconnect`: 연결을 해제합니다.

변경 전에는 항상 파일을 백업하고, 다른 hooks와 상태 표시줄은 그대로 둡니다. 기존 명령형 상태 표시줄은 감싸서 그 출력이 계속 보이게 합니다.

**CLI 위치**: Tidemark는 일반적인 설치 위치와 `PATH`에서 `codex`, `claude`, `agy`를 찾습니다. 메뉴 막대 앱은 셸의 `PATH`를 이어받지 않으므로, CLI가 특이한 위치에 있다면 다음처럼 알려 주고 앱을 다시 실행하세요:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

`CLAUDE_CONFIG_DIR`, `CODEX_HOME`, `GEMINI_HOME`을 옮겼다면 그 위치를 사용합니다.

## 제거

```sh
./scripts/uninstall.sh          # hooks와 앱 제거
./scripts/uninstall.sh --purge  # Tidemark 데이터와 설정까지 삭제
```

## 제한 사항

- macOS 전용입니다.
- 구독 한도는 각 클라이언트 자체 도구에서 읽습니다. 클라이언트의 출력 형식이 바뀌면 Tidemark가 업데이트될 때까지 읽지 못할 수 있습니다. 그동안 패널은 마지막으로 읽은 값과 오류를 보여 줍니다.
- Antigravity에는 hooks가 없어서 대화가 토큰과 한도에는 반영되지만 세션 목록에는 나타나지 않습니다.
- 비용은 비교용 추정치이며 청구서가 아닙니다.

## 개발

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # build/Tidemark.app 생성(애드혹 서명)
./scripts/test.sh                            # 모든 테스트 실행
open -n build/Tidemark.app --args --demo     # 데모 데이터(Mac의 데이터를 읽지 않음)
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # 터미널에 토큰 합계 출력
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today ko   # 패널 스크린샷
```

주요 파일: `Panel.swift`(UI), `Dashboard.swift`(상태, 알림, 소리), `TokenUsage.swift`(대화 기록 읽기와 가격 계산), `Events.swift`(세션 이벤트와 한도), `Hook.swift`(UI 없는 hook 진입점), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift`, `Localization.swift`.

## 기여

이슈와 풀 리퀘스트를 환영합니다. 풀 리퀘스트 전에 `./scripts/test.sh`를 실행해 주세요.

UI 문자열은 영어 원문을 키로 `L("…")`을 통해 호출합니다. 새 문자열을 추가하면 `Localization.swift`에 나머지 9개 언어 번역을 넣어 주세요. `Tests/strings_test.py`가 누락을 확인합니다.

## 라이선스

[MIT](../../LICENSE)

Tidemark는 독립 프로젝트이며 Anthropic, OpenAI, Google과 관련이 없고 승인을 받지 않았습니다. Claude, Codex, Antigravity, Gemini는 각 소유자의 상표입니다.

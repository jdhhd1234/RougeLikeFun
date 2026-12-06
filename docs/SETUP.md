# RougeLike 세팅 가이드

## 1. 프로그램 준비

| 항목 | 버전 | 용도 |
|---|---|---|
| Godot Engine | 4.7.2 (standard, win64) | 게임 엔진. 저장소에 exe 미포함 |
| Aseprite | 1.3.x | 스프라이트 편집 (`assets/sprites/*.aseprite`) |
| Node.js | 18 이상 | bosca-ceoil-mcp, bfxr-mcp |
| Python | 3.13 이상 | aseprite-mcp |
| uv | 최신 | aseprite-mcp 실행 |
| Bosca Ceoil Blue | 3.1.2 | 음악 제작 (선택) |

Godot: https://godotengine.org/download 에서 4.7.2 `Godot_v4.7.2-stable_win64.exe` 다운로드 후 아무 폴더에 둠 (예: `C:\Tools\Godot\`).

## 2. 프로젝트 열기

1. Godot 실행 → Project Manager → Import
2. 이 저장소 폴더의 `project.godot` 선택
3. x64 Native Tools Command Prompt for Visual Studio에서 `native\build.cmd windows` 실행
4. Run (F5) → `main.tscn` 실행

빌드 명령은 저장소 루트에서 실행합니다. Godot를 별도 경로에 설치했다면 두 번째 인자로 다음과 같이 콘솔 실행 파일 경로를 지정하세요.

```bat
native\build.cmd windows "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
```

### WASM 웹 빌드

1. Emscripten SDK를 활성화하고 `native\build.cmd web`을 실행해 `native/bin/ashen_world.wasm`을 생성합니다. Godot를 별도 경로에 설치했다면 두 번째 인자로 콘솔 실행 파일 경로를 지정하세요.
2. Godot 4.7.2의 싱글 스레드 GDExtension Web 템플릿(`web_dlink_nothreads_debug.zip`, `web_dlink_nothreads_release.zip`)을 설치하거나 Web 프리셋의 Custom Template에 지정합니다. 직접 빌드할 때는 Godot 소스에서 `scons platform=web arch=wasm32 threads=no dlink_enabled=yes target=template_release`를 실행합니다. 디버그 템플릿은 `target=template_debug`로 빌드합니다. 같은 Emscripten SDK로 템플릿과 확장을 빌드하세요. [Godot Web 템플릿 빌드 가이드](https://docs.godotengine.org/en/4.7/engine_details/development/compiling/compiling_for_web.html)
3. Project → Export → `Web` 프리셋에서 `build/web/index.html`로 내보냅니다. 브라우저에서 실행할 때는 출력 폴더 전체를 HTTP로 제공해야 합니다.

## 3. 저장소 구조

```
assets/sprites/   캐릭터, 적, 맵, 스킬 (.aseprite 원본 + .png/.gif/_sheet.png)
GAME_DESIGN.md    게임 기획
main.gd / main.tscn   진입 씬
native/          청크 생성과 레벨별 적 생성 규칙(C++)
project.godot     Godot 프로젝트 설정
export_presets.cfg   Web 익스포트 설정
docs/SETUP.md     이 문서
```

Godot 캐시(`.godot/`), 엔진 바이너리(`.tools/`), 빌드 산출물(`native/bin/`, `build/web/*`)은 git 제외.

## 4. MCP 서버 세팅

사용 MCP: `aseprite`, `bosca-ceoil`, `bfxr`. 아래 경로는 예시이므로 본인 환경 경로로 바꿔서 사용.

### 4-1. 사전 설치

```bash
# aseprite-mcp
git clone https://github.com/diivi/aseprite-mcp.git
cd aseprite-mcp
echo "ASEPRITE_PATH=C:/Program Files (x86)/Steam/steamapps/common/Aseprite/Aseprite.exe" > .env
uv sync

# bosca-ceoil-mcp
git clone https://github.com/boraswim/bosca-ceoil-mcp.git
cd bosca-ceoil-mcp && npm install && npm run build

# bfxr-mcp
git clone https://github.com/zaynabed/bfxr-mcp.git
cd bfxr-mcp && npm install
```

`.env`의 `ASEPRITE_PATH`는 Aseprite 실행 파일 경로. 장시간 작업은 `ASEPRITE_TIMEOUT_SECONDS`로 제한 시간 조정 (기본 60초).

### 4-2. Claude Code

```bash
claude mcp add --scope user aseprite -- uv --directory "<aseprite-mcp 경로>" run -m aseprite_mcp
claude mcp add --scope user bosca-ceoil -- node "<bosca-ceoil-mcp 경로>/dist/index.js" --app-path "<boscaceoil-blue.exe 경로>"
claude mcp add --scope user bfxr -- node "<bfxr-mcp 경로>/src/index.js"
claude mcp list
```

### 4-3. Codex (`~/.codex/config.toml`)

```toml
[mcp_servers.aseprite]
command = "uv"
args = ["--directory", "<aseprite-mcp 경로>", "run", "-m", "aseprite_mcp"]

[mcp_servers.bosca-ceoil]
command = "node"
args = ["<bosca-ceoil-mcp 경로>/dist/index.js", "--app-path", "<boscaceoil-blue.exe 경로>"]

[mcp_servers.bfxr]
command = "node"
args = ["<bfxr-mcp 경로>/src/index.js"]
```

### 4-4. OpenCode (`~/.config/opencode/opencode.json`)

```json
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "aseprite": {
      "type": "local",
      "command": ["uv", "--directory", "<aseprite-mcp 경로>", "run", "-m", "aseprite_mcp"],
      "enabled": true
    },
    "bosca-ceoil": {
      "type": "local",
      "command": ["node", "<bosca-ceoil-mcp 경로>/dist/index.js", "--app-path", "<boscaceoil-blue.exe 경로>"],
      "enabled": true
    },
    "bfxr": {
      "type": "local",
      "command": ["node", "<bfxr-mcp 경로>/src/index.js"],
      "enabled": true
    }
  }
}
```

> **OpenCode v2.x 주의**: v2.4.3 기준으로 위의 평면 구조는 인식되지 않음 (`opencode mcp list` → "No MCP servers configured"). 서버들을 `mcp.servers` 아래로 한 단계 넣어야 함:
>
> ```json
> { "$schema": "https://opencode.ai/config.json",
>   "mcp": { "servers": { "bfxr": { "type": "local", "command": ["node", "<bfxr-mcp 경로>/src/index.js"], "enabled": true } } } }
> ```
>
> 실제로 읽힌 설정은 `opencode debug config`로 확인.

### 4-5. 확인

- Claude Code: `claude mcp list` → 3개 모두 Connected
- Codex: `codex mcp list`
- OpenCode: `opencode mcp list` → 3개 모두 connected
- Codex / OpenCode / Claude Code는 설정 후 재시작 필요
- Claude Code의 `claude mcp list`는 **프로젝트 루트에서** 실행할 것. 하위 폴더(예: `.tools/`)에서 실행하면 `.claude/settings.local.json`의 승인 설정이 적용되지 않아 `Pending approval`로 보일 수 있음
- Codex 목록의 `Auth: Unsupported`는 stdio 서버라 인증이 없다는 뜻으로, 오류가 아님

## 5. 주의

- 설정 파일(`~/.claude.json`, `~/.codex/config.toml`, `~/.config/opencode/opencode.json`)에 API 키나 토큰을 넣지 말 것. 필요하면 환경변수로 전달.
- `.env`, `.tools/`는 커밋 금지 (`.gitignore`에 포함).

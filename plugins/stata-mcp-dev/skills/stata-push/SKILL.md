---
name: stata-push
description: "/stata-push 전용 — 인자 없음 = push 앱을 지금 상태 그대로 연다, on = 열고 자동 받기를 켠다, off = 자동 받기를 끈다. 자연어 요청에는 쓰지 않음."
---

# stata-push

인자에 따라 아래 셋 중 하나를 즉시 실행한다.

## `/stata-push` (인자 없음) · `/stata-push on` — push 앱 열기

1. 인자 없음 = `StataMCP:openPushPage()` (지금 상태 그대로 연다) · `on` (또는 `켜기`) = `StataMCP:openPushPage(listen=true)` (「자동 받기」를 켠다).
   내장 브라우저 패널이 없는 곳에서만 `launch=true` 를 함께 넘긴다
2. 여는 법과 듣는 절차(대기 명령 · 이벤트 처리 · 다시 걸기)는 결과의 `guide` 를 그대로 따른다
3. 사용자에게는 한 줄만 말하고 턴을 끝낸다 (기다리며 폴링하지 않는다):
   - 자동 받기가 꺼져 있으면 (`autoReceive` false): "push 앱을 열었습니다 — 결과는 목록에 모입니다. 'push 결과 가져와' 하시면 정리합니다 (자동으로 받으려면 /stata-push on)"
   - 켜져 있으면: "push 앱을 열었습니다 — 보내기를 누르거나 새 push 가 오면 이 대화로 들어옵니다"
4. 대기 명령이 연결 오류로 끝나면 (서버 꺼짐) 다시 걸지 말고 한 줄: "Stata MCP 서버 연결이 끊겼습니다 — Stata 에서 mcp_setup 후 /stata-push"

「[push] #3 #4 …」 메시지를 받으면: 그 id 들을 `getPushResults("<id>")` 로 가져와 정리한다 (`— <요청>` 이 붙어 있으면 그 요청대로).
출력은 `/stata-pull` 과 같은 형식: 첫 줄 `#id · rc · note`, 이어서 output 요약 (외부 지식·추론 추가 금지, 해석은 사용자가 원할 때).

## `/stata-push off` (또는 `끄기` · `stop`) — 듣기 끄기

- `StataMCP:getPushResults("off")` 로 「자동 받기」를 끄고, 백그라운드 대기 명령(curl 대기 · 중계 루프)을 멈춘다 — 이후 결과는 목록에만 쌓인다
- 한 줄: "push 듣기를 껐습니다"

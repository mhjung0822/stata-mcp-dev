---
name: stata-vars
description: "/stata-vars 전용 — openVarsPage 로 Stata MCP 변수 창을 연다 (해석 없음). 자연어 요청에는 쓰지 않음."
---

# stata-vars

`/stata-vars` 호출 시 즉시 실행:

1. `StataMCP:openVarsPage` 를 부른다 — 내장 브라우저 패널이 있으면 (Claude Code 브라우저 패널·코워크 브라우저 패널) `launch=false`, 없으면 (일반 채팅) `launch=true`
2. 결과의 `guide` 대로 연다 · 안내한다

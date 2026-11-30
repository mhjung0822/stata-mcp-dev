---
name: stata-pull
description: "/stata-pull 전용 — getPushResults 로 push·async 결과를 가져와 정리 (외부 지식·추론 추가 없음). 자연어 요청에는 쓰지 않음."
---

# stata-pull

`/stata-pull [mode]` 호출 시:

1. `StataMCP:getPushResults` 실행 — 인자 없으면 `mode=""` (안 읽은 것 중 최고참 pull),
   사용자가 인자를 줬으면 그대로 mode 로 전달
2. 결과 분기:
   - `empty: true` → 응답의 `message` 를 그대로 출력
   - entry 수신 → 첫 줄에 `id / rc / note / durationMs` 요약, 이어서 `output` 을 코드 블록으로 그대로 출력
3. 에러 발생 시 에러 메시지를 코드 블록으로 감싸서 그대로 반환

---
name: stata-graph-export
description: "/stata-graph-export 전용 — Stata 메모리의 그래프를 executeStata 의 graph export 로 PNG 파일에 저장. 자연어 요청에는 쓰지 않음."
---

# stata-graph-export

`/stata-graph-export [name]` 호출 시 즉시 실행:

1. `StataMCP:executeStata` — cmd: ``graph export "`c(pwd)'/g_<지금 시각 yyyymmdd_hhmmss>.png", replace`` (인자가 있으면 `name(<인자>)` 를 덧붙인다)
2. 출력의 `file … saved` 줄의 절대 경로를 `[파일 이름](computer://경로)` 로 한 줄 보인다 · 오류면 출력을 코드 블록으로 그대로
3. 어떠한 해석, 수정, 모델 추론도 하지 않는다

---
name: stata-setup
description: "/stata-setup 전용 — Stata 세션 환경(env·pwd) 확인과 작업 지침 · 시작 문서 불러오기를 정해진 순서로 실행. 자연어 요청에는 쓰지 않음."
---

# stata-setup

`/stata-setup` 호출 시 아래 순서대로 즉시 실행:

1. `StataMCP:getStataInfo` 실행 — `what=["env","pwd"]` (한 번에)
2. `StataMCP:instruction` 을 인자 없이 부르고 결과의 `guide` 대로 한다 — 돌려준 문서가 없으면(꺼져 있음) 아무것도 하지도 묻지도 않는다.

1번 결과는 원문을 그대로 출력하지 않고 **한 문장**으로 알린다 — 예: "연결됐습니다. Stata 19.5 MP이고, 작업 폴더는 `/Users/…` 입니다." (표나 가운뎃점 나열로 적지 않는다)
마지막 답의 순서: 2번 결과에 `greeting` 이 있으면 그것을 코드블록으로 **맨 위**에, 그 아래에 이 한 문장. 인사를 도구 호출 사이에 적지 않는다 (가려져서 안 보인다).
`getStataInfo` 의 env 는 버전·에디션·OS 를 준다 — 새 판 · 받아 둔 판이 있을 때만 `mcp_latest` · `mcp_staged` 와 안내 `guide` 가 더 붙는다 (경로·한계값은 오지 않음 — sysdir 등이 필요하면 그때 `executeStata("sysdir")` 로 조회).

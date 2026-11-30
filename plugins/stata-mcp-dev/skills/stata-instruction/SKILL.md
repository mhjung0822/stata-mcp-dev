---
name: stata-instruction
description: "/stata-instruction 전용 — Stata 작업 지침 · 시작 지침을 instruction 도구로 불러오거나 보고 고친다. 자연어 요청에는 쓰지 않음."
---

# stata-instruction

`StataMCP:instruction` 하나로 처리하고, 결과의 `guide` 대로 한다.

- `/stata-instruction` 만 쳤을 때 — `instruction()` 을 인자 없이 불러온다 (꺼져 있으면 한 줄로만 알린다)
- 뒤에 요청이 붙었을 때 ("시작 지침 보여 줘", "해석은 짧게 추가해 줘", "시작 지침 꺼 줘") — 그 요청대로 `instruction` 을 부른다. 인자를 고르는 법은 도구 설명을 따른다

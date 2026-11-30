---
name: stata-instruction
description: "Stata 작업 지침 · 시작 문서를 불러오거나 고친다 — /stata-instruction 을 입력했거나 '현재 지침 보여 줘', '시작 지침이 뭐야?', '지침 고쳐 줘', '앞으로 결과 해석은 짧게 해 줘', '시작할 때 묻지 마' 처럼 Stata 작업 지침 · 시작 지침을 보거나 바꿔 달라고 할 때."
---

# stata-instruction

지침은 이 PC 에 문서 둘로 저장돼 있다 — `instruction`(일하는 방식 · 결과를 보여 주는 방식, 대화 내내) 과 `start`(대화를 시작할 때 할 일).
다루는 도구는 `StataMCP:instruction` 하나다.

## 불러오기 — `/stata-instruction` 만 쳤을 때
`instruction()` 을 인자 없이 부르고 결과의 `guide` 대로 한다. 돌려준 문서가 없으면(꺼져 있음) 아무것도 하지 않고 한 줄로만 알린다.

## 보기 — "현재 지침 보여 줘", "시작 지침이 뭐야?"
`instruction(doc=…)` 으로 그 문서를 읽어 그대로 보여 준다 (시작 지침을 물으면 `doc="start"`, 그 밖은 `doc="instruction"`). 꺼져 있으면 꺼져 있다고 함께 알린다.
보여 주기만 한다 — 적힌 일을 실행하지 않고 아무것도 저장하지 않는다.

## 고치기 — "… 추가해 줘", "앞으로 … 하지 마", "시작할 때 변수 창은 그냥 열어 줘"
1. 어느 문서인지 가린다 — 대화를 시작할 때 하는 일이면 `start`, 그 밖은 `instruction`
2. `instruction(doc=…)` 으로 지금 글을 읽는다
3. 바뀌는 줄만 보여 주고 확인받는다 (전체를 다시 적지 않는다)
4. `instruction(doc=…, text=<고친 전체 글>)` 로 저장하고 결과의 `guide` 대로 한다

`start` 글의 ````hello` 칸은 서버가 Stata 창에 찍는 인사 그림이고, ````reply` 칸은 채팅에 보여 주는 Stata 쪽 답이다 (`<version>` 은 서버가 Stata 버전으로 채운다) —
다른 것을 고칠 때는 두 칸을 글자 그대로 둔다. "인사 바꿔 줘", "고양이는 빼 줘" 처럼 인사를 말할 때만 고치거나 지운다 (`hello` 그림은 8줄 · 줄당 80자까지).

## 켜고 끄기 · 되돌리기
지침은 둘이다 — 어느 쪽인지 말에 드러나지 않으면 ("지침 꺼 줘", "기본으로 되돌려 줘") AskUserQuestion 으로 먼저 묻는다: ["작업 지침", "시작 지침", "둘 다"].
- "시작 지침 꺼 줘", "시작할 때 묻지 마" → `instruction(doc="start", on=false)` · "다시 물어봐", "시작 지침 켜 줘" → `on=true`
- "작업 지침 꺼 줘" → `instruction(doc="instruction", on=false)` · "작업 지침 켜 줘" → `on=true` 뒤 `instruction()` 으로 불러온다
- "… 기본으로 되돌려 줘" → `instruction(doc=…, reset=true)` — 고친 글은 직전 판으로 남는다고 알린다
- "방금 고친 것 취소해 줘", "직전 판으로 되돌려 줘" → `instruction(doc=…, undo=true)` (방금 고친 문서) — 직전 판과 지금 글을 맞바꾼다 (한 번 더 하면 취소). 돌아온 글에서 달라진 줄만 알려 준다

## 예전 지침 스킬에서 옮기기
사용자가 직접 올린 `stata-instruction` 스킬(이 플러그인의 것이 아닌 것)이 스킬 목록에 따로 있고 `instruction(doc="instruction")` 의 `source` 가 `default` 면,
"예전 지침 스킬의 내용을 옮길까요?" 라고 한 번 묻는다. "네" 면 그 스킬을 읽어 머리말을 뺀 본문을 `text` 로 저장하고, 이제 그 스킬은 지워도 된다고 알린다.

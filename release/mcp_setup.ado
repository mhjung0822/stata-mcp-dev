*! mcp_setup  v0.5.0  30nov2026
*!
*! Stata-MCP 단일 진입점 — 설치 · 연결 · 업데이트를 이 명령 하나로 (구 mcp_set · mcp_connect 흡수).
*! mcp_connect 는 이 명령을 부르는 별칭으로 남는다 (서버의 콘솔 Stata 띄우기 · 옛 문서용).
*!
*! Usage:
*!   mcp_setup, install clear  // 클린 설치 — 최신 판 전체를 다시 받아 깔고 업데이트 기록을 비운다 (설정 · 지침 · 로그는 그대로)
*!   mcp_setup, clear      // 업데이트 기록만 비움 — 받아 둔 판 · 이전 판 보관본 (깔린 프로그램은 그대로)
*!   mcp_setup, install    // 첫 설치 — 드론 · 서버 실행 파일 · help DB 를 고정 자리(~/.stata_mcp/bin)에 받고 메뉴 등록 → 이어서 연결
*!   mcp_setup             // 연결 — 서버 + 드론 기동 (네트워크 안 탐. help DB 가 없으면 1회 제안)
*!   mcp_setup, reset      // 드론 · 서버 내렸다 다시 연결
*!   mcp_setup, shutdown   // 이 Stata 의 드론 종료 (서버는 마지막 Stata 가 빠지면 스스로 종료)
*!   mcp_setup, status     // 연결 상태 · 주소 · 포트 · 설정 · 로그 (연결할 때는 "Connecting .... done" 한 줄만 낸다)
*!   mcp_setup, status version  // 판만 — Installed · Downloaded · Previous (/stata-setup 의 되돌림 판정)
*!   mcp_setup, name(agent1) bridgeport(8090) droneport(9001)   // 연결 옵션
*!   mcp_setup, update     // 새 판을 받아 둔다 — 연결 중에도 된다. 연결 전이면 곧바로, 연결 중이면 Stata 재시작 뒤 첫 mcp_setup 이 덮어쓴다
*!   mcp_setup, rollback   // 지난 판으로 (덮어쓰기는 update 와 같은 길). 되돌린 판까지는 업데이트 알림을 끈다
*!   mcp_setup, updatedb   // help DB 만, 판과 무관하게 새로 (다이얼로그 [Update help DB] 버튼용) — 메뉴/허브 생략
*!   mcp_setup, updatecheck(off|on)  // 연결 시 새 버전 확인 + 연결 횟수 집계 끄기/켜기
*!   mcp_setup, server     // 서버 실행 파일만 받아 ~/.stata_mcp/bin 에 둔다 (mcp_server 가 파일이 없을 때 부른다)
*!
*! 이 파일은 얇은 껍데기다. 본체는 mcp_setup_main.ado, 받기 · 덮어쓰기는 mcp_stage.ado, 경로는 mcp_path.ado.
*! 받아 둔 업데이트(~/.stata_mcp/pkg)는 이 세션에 드론이 올라오기 전에만 덮어쓴다. 덮어쓴 뒤에는 본체들을 내려
*! 디스크의 새 ado 를 읽게 한다 — 실행 중인 프로그램은 자기를 내릴 수 없어서(Stata 실측: program drop 이 조용히 무시되고
*! 옛 코드가 남는다) 이 껍데기만 옛 것으로 남는다. 그래서 이 파일에는 판마다 바뀔 일이 없는 것만 둔다.

cap program drop mcp_setup
program mcp_setup
    version 17.0
    if "$MCP_DRONE_LOADED" != "1" _mcp_setup_apply
    mcp_setup_main `0'
    * update · rollback 이 방금 받아 두었고 아직 드론이 없으면 곧바로 덮어쓴다 (재시작 불필요)
    if "$MCP_STAGE_JUST" == "1" {
        global MCP_STAGE_JUST
        if "$MCP_DRONE_LOADED" != "1" {
            _mcp_setup_apply
            if substr("`c(locale_ui)'", 1, 2) == "ko" di as text "  연결: {stata mcp_setup:mcp_setup}"
            else di as text "  Connect: {stata mcp_setup:mcp_setup}"
        }
    }
end

cap program drop _mcp_setup_apply
program _mcp_setup_apply
    capture noisily mcp_stage, apply
    if r(applied) == 1 {
        * ado 가 바뀌었다 — 올라와 있던 본체들을 내려 다음 호출 때 새 파일을 읽게 한다 (파일마다 맨 위 프로그램만 내리면
        * 그 파일을 다시 읽을 때 딸린 프로그램도 새로 정의된다 — 실측)
        foreach p in mcp_setup_main mcp_stage mcp_path mcp_server llm mcp_menu mcp mcp_watchdog ///
                     mcp_uninstall mcp_connect mcp_proc mcp_analysis_setup graph_meta_put mcp_load_serset {
            capture program drop `p'
        }
    }
end

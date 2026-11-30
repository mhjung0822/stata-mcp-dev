*! mcp_uninstall  v0.7.0  30nov2026
*!
*! Stata-MCP 제거 — `net install` 한 PLUS 레이아웃만. 개발/수동 위치
*! (c(sysdir_personal), ~/Documents/StataMCP/)는 건드리지 않는다.
*! 되돌리기 어려우므로 dry-run 기본 + 명시 confirm.
*!
*! Usage:
*!   mcp_uninstall              // 미리보기 (삭제 안 함)
*!   mcp_uninstall, confirm     // PLUS 의 ado/dlg/jar + 메뉴 등록 + net 추적 제거
*!   mcp_uninstall, confirm all // + 설정/지침 데이터까지
*!
*! 제거 방식 (confirm):
*!   1) mcp_stage, trkclean → ado uninstall "stata-mcp" — 중복 기록을 한 건으로 줄인 뒤 파일 + stata.trk 추적 정리
*!      (이름은 따옴표 필수 — 맨 이름은 "-" 때문에 r(101))
*!   2) 직접 erase  — c(sysdir_plus) 의 정확한 경로로 잔여 파일 확실히 제거.
*!
*! 주의: 공백 포함 경로(Application Support)를 sub-program 인자로 넘기면
*!       매크로 파싱이 깨지므로, erase 로직은 인라인으로 둔다.

cap program drop mcp_uninstall
program mcp_uninstall
    version 17.0
    syntax [, CONFIRM ALL]

    local plus `"`c(sysdir_plus)'"'
    * mcp_*_license.ado / mcp_edit_instructions.ado = 폐기된 레거시 (구 설치본 정리용)
    local ados                                                   ///
        mcp_connect.ado mcp_server.ado mcp_edit_license.ado      ///
        mcp_edit_instructions.ado mcp_load_serset.ado llm.ado    ///
        graph_meta_put.ado mcp.ado mcp.dlg mcp_setup.ado         ///
        mcp_menu.ado mcp_set_license.ado mcp_get_license.ado     ///
        mcp_uninstall.ado mcp_setup_main.ado mcp_stage.ado       ///
        mcp_path.ado mcp_watchdog.ado mcp_proc.ado               ///
        mcp_analysis_setup.ado
    local jars stata-drone.jar stata-mcp-server.jar
    local data stata_mcp.properties stata_mcp_instructions.md    ///
        stata_mcp_instructions_example_full.md                   ///
        stata_mcp_instructions_example_compact.md

    * ─── 대상 경로 목록 구성 (plus 만) ───────────────────────────────────
    *   nfiles / P`i' 에 절대경로 누적 (공백 경로라 list 매크로 대신 인덱스 사용)
    local nfiles 0
    foreach f of local ados {
        local c1 = substr("`f'", 1, 1)
        local ++nfiles
        local P`nfiles' `"`plus'`c1'/`f'"'
    }
    foreach j of local jars {
        local ++nfiles
        local P`nfiles' `"`plus'jar/`j'"'
    }
    * Go 서버 실행 파일 — 고정 자리(~/.stata_mcp/bin, mcp_setup 이 받아 둔 것) · 이전 베타가 ado 폴더(s/)에 두던 것
    * 홈 폴더 — 환경 변수(USERPROFILE)로 읽으면 Windows 에서 한글 사용자 이름이 깨진다 (Stata 17 실측).
    * Stata 가 아는 ~ 로 가서 그 경로를 읽고 돌아온다.
    local old `"`c(pwd)'"'
    quietly cd ~
    local home `"`c(pwd)'"'
    quietly cd `"`old'"'
    * 고정 자리 = 서버 실행 파일 · 드론 jar · help DB (0.14.2 부터 드론 · help DB 도 여기)
    foreach x in stata-mcp-server stata-mcp-server.exe stata-mcp-server.exe.old VERSION stata-drone.jar ///
                 stata_cmd_index.json stata_help_corpus.jsonl help_index_v2.json help_nodes_v2.jsonl HELPDB_VERSION {
        local ++nfiles
        local P`nfiles' `"`home'/.stata_mcp/bin/`x'"'
    }
    * 옛 자리(PLUS jar/)의 help DB
    foreach x in stata_cmd_index.json stata_help_corpus.jsonl help_index_v2.json help_nodes_v2.jsonl HELPDB_VERSION {
        local ++nfiles
        local P`nfiles' `"`plus'jar/`x'"'
    }
    * 받아 둔 판 (~/.stata_mcp/pkg/<판>/ · STAGED · CURRENT · PREV) — 폴더는 지운 뒤 비면 지운다
    local pkg `"`home'/.stata_mcp/pkg"'
    local pdirs : dir `"`pkg'"' dirs "*"
    foreach dd of local pdirs {
        local pfl : dir `"`pkg'/`dd'"' files "*"
        foreach x of local pfl {
            local ++nfiles
            local P`nfiles' `"`pkg'/`dd'/`x'"'
        }
    }
    foreach x in STAGED CURRENT PREV BASE {
        local ++nfiles
        local P`nfiles' `"`pkg'/`x'"'
    }
    foreach x in skip_update helpdb_skip {
        local ++nfiles
        local P`nfiles' `"`home'/.stata_mcp/`x'"'
    }
    foreach x in stata-mcp-server stata-mcp-server.exe {
        local ++nfiles
        local P`nfiles' `"`plus's/`x'"'
    }
    if "`all'" != "" {
        foreach x of local data {
            local ++nfiles
            local P`nfiles' `"`plus'jar/`x'"'
        }
        * 설정 파일의 기본 자리 (서버 로그 폴더 ~/.stata_mcp/server-logs 는 남김 — Stata 는 빈 폴더만 지울 수 있다)
        local ++nfiles
        local P`nfiles' `"`home'/.stata_mcp/stata_mcp.properties"'
    }

    * ─── 미리보기 ────────────────────────────────────────────────────────
    if "`confirm'" == "" {
        di as text ""
        di as text "{bf:[Stata-MCP] Uninstall preview}  (net install / PLUS only — nothing deleted yet)"
        di as text "Files to remove (only existing shown):"
        forvalues i = 1/`nfiles' {
            capture confirm file `"`P`i''"'
            if !_rc di as text "  - " as result `"`P`i''"'
        }
        di as text ""
        di as text "  Delete now:            {stata mcp_uninstall, confirm:mcp_uninstall, confirm}  (keeps settings/instructions)"
        di as text "  Delete all incl. data: {stata mcp_uninstall, confirm all:mcp_uninstall, confirm all}"
        di as text ""
        exit
    }

    * ─── 실제 제거 ───────────────────────────────────────────────────────
    di as text "[Uninstall] Stopping server/drone..."
    capture mcp_setup, shutdown
    sleep 2500

    _mcp_unreg_menu
    global MCP_MENU_REGISTERED ""

    * net 추적 정리 — 중복 기록을 최신 한 건으로 줄인 뒤 지운다. 이름은 따옴표로: 맨 이름(stata-mcp)은 "-" 때문에
    * Stata 가 변수 목록으로 읽어 늘 r(101) "varlist not allowed" 였다 (11-30 실측 — 그동안 이 줄은 한 번도 안 됐다)
    capture mcp_stage, trkclean
    capture ado uninstall "stata-mcp"

    di as text "[Uninstall] Deleting files (PLUS):"
    forvalues i = 1/`nfiles' {
        capture confirm file `"`P`i''"'
        if !_rc {
            capture erase `"`P`i''"'
            if !_rc di as text  "  Deleted: " as result `"`P`i''"'
            else    di as error "  Failed:  " `"`P`i''"'
        }
    }

    foreach dd of local pdirs {
        capture rmdir `"`pkg'/`dd'"'
    }
    capture rmdir `"`pkg'"'
    capture rmdir `"`home'/.stata_mcp/bin"'
    global MCP_JAR
    di as text "[Uninstall] Done. Restart Stata to clear the menu/commands from memory."
    if "`all'" == "" {
        di as text "  (settings/instructions kept — use {stata mcp_uninstall, confirm all:mcp_uninstall, confirm all} to remove them)"
    }
end

* profile.do 에서 mcp_menu 등록 블록 제거 (c(sysdir_stata)/profile.do)
cap program drop _mcp_unreg_menu
program _mcp_unreg_menu
    local pf `"`c(sysdir_stata)'profile.do"'
    capture confirm file `"`pf'"'
    if _rc exit
    tempname rfh
    local nkeep 0
    file open `rfh' using `"`pf'"', read text
    file read `rfh' pline
    while r(eof) == 0 {
        if !regexm(`"`macval(pline)'"', "mcp_menu") ///
         & !regexm(`"`macval(pline)'"', "Stata-MCP: User") {
            local ++nkeep
            local K`nkeep' `"`macval(pline)'"'
        }
        file read `rfh' pline
    }
    file close `rfh'
    tempname wfh
    file open `wfh' using `"`pf'"', write text replace
    forvalues i = 1/`nkeep' {
        file write `wfh' `"`macval(K`i')'"' _n
    }
    file close `wfh'
    di as text "  Removed menu registration: " as result `"`pf'"'
end

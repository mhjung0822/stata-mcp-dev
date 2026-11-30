*! mcp_menu  v0.3.1  12aug2026
*!
*! Stata-MCP 제어판(db mcp)을 Stata 의 User 메뉴에 등록.
*! 메뉴는 세션마다 초기화되므로 profile.do 에서 매 시작 시 호출해야 한다.
*!
*! Usage:
*!   mcp_menu            // 현재 세션 메뉴에 등록 (User ▸ Stata-MCP ▸ 제어판...)
*!   mcp_menu, install   // 위 등록 + profile.do 에 'capture mcp_menu' 영구 추가
*!
*! install:
*!   - profile.do 가 있으면  → 맨 아래에 'capture mcp_menu' 추가
*!   - 없으면               → profile.do 생성 후 추가
*!   - 이미 들어있으면       → 중복 추가 안 함 (멱등)
*!   대상 = findfile 로 찾은 기존 profile.do, 없으면 c(sysdir_personal) 에 생성
*!         (Stata 설치폴더 c(sysdir_stata) 는 Windows 권한 문제로 회피).
*!
*! 주의: window menu clear 는 쓰지 않는다(다른 패키지가 등록한 메뉴 보존).

cap program drop mcp_menu
program mcp_menu
    version 17.0
    syntax [, INSTALL]

    * ─── install: profile.do 에 영구 등록 ────────────────────────────────
    if "`install'" != "" {
        * profile.do 탐색: findfile 로 adopath 전체에서 찾음 → 있으면 그 위치에 append.
        * 없으면 c(sysdir_personal) 에 생성 (adopath 에 있어 시작 시 로드됨).
        * Stata 설치폴더(c(sysdir_stata))는 Windows Program Files 라 쓰기권한 없을 수 있어 피함.
        capture findfile profile.do
        if !_rc {
            local pf `"`r(fn)'"'
        }
        else {
            local pf `"`c(sysdir_personal)'profile.do"'
            * 클린 설치에선 personal 디렉터리가 없어 file open 이 실패한다
            * (file open 은 디렉터리를 만들어주지 않음) — 미리 생성, 있으면 무해
            capture mkdir `"`c(sysdir_personal)'"'
        }

        * 존재 여부 + 이미 등록됐는지 검사
        local exists 0
        local found  0
        capture confirm file `"`pf'"'
        if !_rc {
            local exists 1
            tempname rfh
            file open `rfh' using `"`pf'"', read text
            file read `rfh' line
            while r(eof) == 0 {
                if regexm(`"`macval(line)'"', "mcp_menu") local found 1
                file read `rfh' line
            }
            file close `rfh'
        }

        if `found' {
            di as text "[Menu] Already registered in profile.do → " as result `"`pf'"'
        }
        else {
            tempname wfh
            capture {
                if `exists' {
                    file open `wfh' using `"`pf'"', write text append
                }
                else {
                    file open `wfh' using `"`pf'"', write text replace
                }
                file write `wfh' _n "* --- Stata-MCP: add the control panel to the User menu (each session) ---" _n
                file write `wfh' "capture mcp_menu" _n
                file close `wfh'
            }
            if _rc {
                capture file close `wfh'
                di as error "[Menu] Could not write profile.do (possibly a permission problem): " `"`pf'"'
                di as error `"        Add this line to profile.do yourself: capture mcp_menu"'
                exit
            }
            if `exists' {
                di as text "[Menu] Appended to profile.do → " as result `"`pf'"'
            }
            else {
                di as text "[Menu] Created profile.do and added → " as result `"`pf'"'
            }
        }
    }

    * ─── 현재 세션 메뉴 등록 (세션당 1회만 — 중복 append 방지) ────────────
    * window menu 엔 "있으면 skip" 이 없어서, 가드 없이 여러 번 부르면
    * "Stata-MCP" 메뉴가 중복으로 쌓인다. 세션 전역 플래그로 1회만 등록.
    if "$MCP_MENU_REGISTERED" == "" {
        capture window menu append submenu "stUser" "Stata-MCP"
        capture window menu append item    "Stata-MCP" "Control Panel..." "db mcp"
        window menu refresh
        global MCP_MENU_REGISTERED 1
    }
end

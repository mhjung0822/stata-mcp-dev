*! mcp_setup_main  v0.5.0  30nov2026
*!
*! mcp_setup 의 본체 — 사용법 · 옵션은 mcp_setup.ado 머리말. 직접 부르지 않는다.
*! (mcp_setup 은 받아 둔 업데이트를 먼저 덮어쓰고 이 본체를 디스크에서 새로 읽게 하는 얇은 껍데기다 —
*!  실행 중인 프로그램은 자기를 내릴 수 없어서 둘로 나눴다)
*!
*! 고정 자리 ~/.stata_mcp/bin = 서버 실행 파일 · 드론 jar · help DB (mcp_path). PLUS 에는 ado 만 (net install).
*! 채널: 받는 주소는 mcp_path.ado 의 base 줄(패키징 때 바뀐다). channel 은 go — Java 서버 판은 v0.13.7 로 얼림.

cap program drop mcp_setup_main
program mcp_setup_main
    version 17.0
    syntax [, INSTALL CLEAR UPDATEDB UPDATE ROLLBACK UPDATECHECK(string) SERVER STATUS ///
              RESET SHUTDOWN NAME(string) BRIDGEPORT(integer 8080) DRONEPORT(integer 0)]

    local ko = substr("`c(locale_ui)'", 1, 2) == "ko"   // Stata 화면 언어가 한국어면 업데이트 안내를 한글로
    mcp_path
    local base `"`r(base)'"'
    local bindir `"`r(bin)'"'
    local mcpdir `"`r(dir)'"'
    local channel "go"

    * ─── server: 서버 실행 파일만 (mcp_server 가 없을 때 부른다) ────────────
    if "`server'" != "" {
        _mcp_setup_server, base("`base'") channel("`channel'")
        exit
    }

    * ─── status: 연결 상태 · 설정 · 로그 (아무것도 바꾸지 않는다) ──
    if "`status'" != "" {
        _mcp_setup_status, base("`base'") bridgeport(`bridgeport')
        exit
    }

    * ─── 연결 (옵션 없음 · reset · shutdown) — 받기 옵션이 없으면 여기서 끝 ──
    * 매일 치는 명령이라 네트워크를 타지 않는다. 판 확인은 install · update 와 드론의 업데이트 알림 몫.
    * ─── clear (install 없이): 업데이트 기록만 비운다 — 받아 둔 판 · 이전 판 보관본. 깔린 프로그램은 그대로 ──
    if "`clear'" != "" & "`install'" == "" {
        mcp_stage, clear
        if `ko' {
            di as text "[Setup] 업데이트 기록을 비웠습니다 (받아 둔 판 · 이전 판) - 깔린 프로그램은 그대로입니다."
            di as text "        되돌리기는 다음 업데이트부터 다시 됩니다. 최신 판으로 다시 설치: {stata mcp_setup, install clear:mcp_setup, install clear}"
        }
        else {
            di as text "[Setup] Update records cleared (downloaded and previous versions) - the installed program is unchanged."
            di as text "        Rollback is available again after the next update. To reinstall the latest: {stata mcp_setup, install clear:mcp_setup, install clear}"
        }
        exit
    }

    if "`install'`update'`updatedb'`rollback'" == "" & `"`updatecheck'"' == "" {
        _mcp_setup_connect, `reset' `shutdown' name(`"`name'"') bridgeport(`bridgeport') droneport(`droneport')
        exit
    }

    * ─── update · rollback: 받아 두기만 (연결 중에도 된다) ─────────────────
    * 덮어쓰기는 이 세션에 드론이 올라오기 전에만 — 연결 중이면 재시작 뒤 첫 mcp_setup 이, 아니면 껍데기(mcp_setup)가 곧바로.
    * 옛 서버는 그 mcp_setup 이 판을 견줘 바꾼다 (Claude 는 브릿지가 다시 붙는다 — 그대로 둬도 된다).
    if "`update'`rollback'" != "" {
        if "`update'" != "" mcp_stage, get base(`"`base'"')
        else                mcp_stage, rollback
        if r(ok) != 1 exit
        local ver `"`r(ver)'"'
        if "$MCP_DRONE_LOADED" == "1" {
            if `ko' di as text "[Setup] v`ver' 를 받아 두었습니다 - {bf:Stata 를 재시작}한 뒤 mcp_setup 을 실행하면 적용됩니다. (Claude 는 켜 둔 채로 괜찮습니다)"
            else    di as text "[Setup] v`ver' is ready - {bf:restart Stata}, then run mcp_setup to apply. (Claude can stay open)"
        }
        else global MCP_STAGE_JUST 1
        exit
    }

    * ─── 고정 자리 = 드론 jar · help DB · 서버 실행 파일 ───────────────────
    capture mkdir `"`mcpdir'"'
    capture mkdir `"`bindir'"'
    local jardir `"`bindir'/"'

    * ─── updatecheck(off|on): ~/.stata_mcp/stata_mcp.properties 의 UPDATE_CHECK 기록 ──
    * 드론(UpdateCheck)이 기동 시 같은 파일을 읽는다. 다른 줄은 보존 (mcp_watchdog 와 같은 방식).
    * 새 파일이 아직 없으면 예전 자리(드론 jar 옆)의 내용을 바탕으로 쓴다 = 처음 쓸 때 옮겨짐.
    if `"`updatecheck'"' != "" {
        local v = lower(strtrim(`"`updatecheck'"'))
        if !inlist("`v'", "on", "off") {
            di as error "[Setup] updatecheck() must be on or off"
            exit 198
        }
        local old `"`c(pwd)'"'
        quietly cd ~
        local home `"`c(pwd)'"'
        quietly cd `"`old'"'
        capture mkdir `"`home'/.stata_mcp"'
        local props `"`home'/.stata_mcp/stata_mcp.properties"'
        local src `"`props'"'
        capture confirm file `"`props'"'
        if _rc local src `"`c(sysdir_plus)'jar/stata_mcp.properties"'
        tempname in out
        tempfile tmp
        local wrote = 0
        quietly {
            file open `out' using `"`tmp'"', write text replace
            capture confirm file `"`src'"'
            if !_rc {
                file open `in' using `"`src'"', read text
                file read `in' line
                while r(eof) == 0 {
                    if strpos(`"`macval(line)'"', "UPDATE_CHECK") == 1 {
                        file write `out' "UPDATE_CHECK=`v'" _n
                        local wrote = 1
                    }
                    else file write `out' `"`macval(line)'"' _n
                    file read `in' line
                }
                file close `in'
            }
            if !`wrote' file write `out' "UPDATE_CHECK=`v'" _n
            file close `out'
            copy `"`tmp'"' `"`props'"', replace
        }
        if "`v'" == "off" di as text "[Setup] Update check and connection count on connect: OFF"
        else              di as text "[Setup] Update check and connection count on connect: ON"
        di as text "        (applies from the next mcp_setup)"
        exit
    }

    * ─── install: 드론 jar · 서버 · help DB 를 받아 고정 자리에 (update 와 같은 길) ──
    if "`install'" != "" {
        * clear = 클린 설치: 최신 판 전체를 받은 뒤에(받기가 실패하면 아무것도 안 지움) 그 밖의 기록을 비우고 새로 깐다.
        * 받기는 늘 ado · 드론 · 서버 전체이고 서버는 늘 --force 로 깔리므로, 판이 같아도 전부 다시 깔린다.
        if "`clear'" != "" {
            if `ko' di as text "[Setup] 클린 설치 - 최신 판을 받은 뒤 업데이트 기록을 비우고 새로 깝니다 ..."
            else    di as text "[Setup] Clean install - downloading the latest version, then resetting update records ..."
        }
        mcp_stage, get base(`"`base'"')
        if r(ok) != 1 exit
        local ver `"`r(ver)'"'
        if "`clear'" != "" mcp_stage, clear keep(`"`ver'"')
        if "$MCP_DRONE_LOADED" == "1" {
            if `ko' di as text "[Setup] v`ver' 를 받아 두었습니다 - {bf:Stata 를 재시작}한 뒤 mcp_setup 을 실행하면 적용됩니다."
            else    di as text "[Setup] v`ver' is ready - {bf:restart Stata}, then run mcp_setup to apply."
            exit
        }
        capture noisily mcp_stage, apply bridgeport(`bridgeport')
    }

    * ─── help DB (updatedb — 판과 무관하게 새로) ──────────────────────────
    if "`updatedb'" != "" {
    local files stata_cmd_index.json stata_help_corpus.jsonl help_index_v2.json help_nodes_v2.jsonl

    di as text "[Setup] help DB → " as result `"`jardir'"'
    * 판 표시 — 받는 곳의 HELPDB_VERSION 과 깔린 것이 같고 파일이 다 있으면 받지 않는다 (help DB 는 32MB 인데 거의 안 바뀐다).
    * updatedb 는 판과 무관하게 새로 받는다. 받는 곳에 판 표시가 없으면(옛 배포) 없는 파일만 받는다.
    local hwant ""
    local hhave ""
    tempname hf
    tempfile hv
    capture copy `"`base'/HELPDB_VERSION"' `"`hv'"', replace
    if !_rc {
        file open `hf' using `"`hv'"', read text
        file read `hf' hwant
        file close `hf'
    }
    capture confirm file `"`jardir'HELPDB_VERSION"'
    if !_rc {
        file open `hf' using `"`jardir'HELPDB_VERSION"', read text
        file read `hf' hhave
        file close `hf'
    }
    local hwant = strtrim(`"`hwant'"')
    local hhave = strtrim(`"`hhave'"')
    local allthere = 1
    foreach f of local files {
        capture confirm file `"`jardir'`f'"'
        if _rc local allthere = 0
    }
    local ndl = 0
    local nskip = 0
    local nfail = 0
    if "`updatedb'" == "" & `allthere' & `"`hwant'"' != "" & `"`hwant'"' == `"`hhave'"' {
        di as text "[Setup] help DB - up to date (`hhave')"
    }
    else {
        foreach f of local files {
            local dest `"`jardir'`f'"'
            if "`updatedb'" == "" & `"`hwant'"' == "" {
                capture confirm file `"`dest'"'
                if !_rc {
                    local nskip = `nskip' + 1
                    continue
                }
            }
            di as text "  downloading: `f' ..."
            capture copy `"`base'/`f'"' `"`dest'"', replace
            if _rc {
                di as error "  failed: `f'  (rc=`=_rc')"
                local nfail = `nfail' + 1
            }
            else {
                local ndl = `ndl' + 1
            }
        }
        di as text "[Setup] help DB - downloaded `ndl', present `nskip', failed `nfail'"
        if `nfail' > 0 {
            di as error "[Setup] Some downloads failed - check internet/firewall, then retry: mcp_setup, updatedb"
        }
        else if `"`hwant'"' != "" {
            quietly copy `"`hv'"' `"`jardir'HELPDB_VERSION"', replace
        }
    }

    * updatedb = help DB 갱신만 (다이얼로그 [Update help DB] 버튼) — 메뉴 등록/허브 생략
    di as text "[Setup] help DB updated."
    exit
    }

    * ─── 레거시 정리 — 라이선스 체계 폐기(v0.12.22)로 남은 ado 제거 ────────
    * net install 은 pkg 에서 빠진 옛 파일을 지우지 않으므로 여기서 정리.
    foreach f in mcp_set_license.ado mcp_get_license.ado mcp_edit_license.ado {
        capture confirm file `"`c(sysdir_plus)'m/`f'"'
        if !_rc {
            capture erase `"`c(sysdir_plus)'m/`f'"'
            if !_rc di as text "[Setup] removed legacy file: `f'"
        }
    }

    * ─── 제어판 메뉴 등록 (profile.do) ───────────────────────────────────
    di as text "[Setup] Registering the control panel menu..."
    capture mcp_menu, install
    if _rc {
        di as error "[Setup] Menu registration failed - run manually: mcp_menu, install"
    }

    * ─── 설정 허브 (클릭 링크) ──────────────────────────────────────────
    di as text ""
    di as text "{bf:[Stata-MCP] Setup}"
    di as text "  Connect:            {stata mcp_setup:mcp_setup}"
    di as text "  Reconnect:          {stata mcp_setup, reset:mcp_setup, reset}"
    di as text "  Disconnect:         {stata mcp_setup, shutdown:mcp_setup, shutdown}"
    di as text "  Update help DB:     {stata mcp_setup, updatedb:mcp_setup, updatedb}"
    di as text "  Update:             {stata mcp_setup, update:mcp_setup, update}"
    di as text "  Previous version:   {stata mcp_setup, rollback:mcp_setup, rollback}"
    di as text "  Uninstall:          {stata mcp_uninstall:mcp_uninstall}"
    di as text ""

    * ─── install: 받은 뒤 바로 연결 ──
    if "`install'" != "" {
        _mcp_setup_connect, name(`"`name'"') bridgeport(`bridgeport') droneport(`droneport')
    }
end

* 서버 실행 파일을 고정 자리(~/.stata_mcp/bin)에 맞춘다.
*   go 채널   — base 의 VERSION 과 고정 자리의 VERSION 이 다르면 실행 파일을 받아 둔다. 남은 서버 jar 는 치운다.
*   java 채널 — 고정 자리에 남은 Go 실행 파일을 치운다 (베타에서 정식으로 돌아온 경우).
* 실패해도 오류로 끝내지 않는다 — 서버는 Claude 플러그인이 띄울 수도 있다.
cap program drop _mcp_setup_server
program _mcp_setup_server
    version 17.0
    syntax , BASE(string) CHANNEL(string)
    * 고정 자리 — mcp_server.ado 의 _mcp_server_bin · 실행 파일 쪽 install.go 와 같은 자리.
    * 경로는 양 OS 모두 / 로 (Windows 의 Stata · winexec 도 받는다. 백슬래시는 매크로 앞에서 이스케이프로 읽힐 수 있다)
    local win = "`c(os)'" == "Windows"
    * 홈 폴더 — 환경 변수(USERPROFILE)로 읽으면 Windows 에서 한글 사용자 이름이 깨진다 (Stata 17 실측).
    * Stata 가 아는 ~ 로 가서 그 경로를 읽고 돌아온다.
    local old `"`c(pwd)'"'
    quietly cd ~
    local home `"`c(pwd)'"'
    quietly cd `"`old'"'
    local name = cond(`win', "stata-mcp-server.exe", "stata-mcp-server")
    local dir  `"`home'/.stata_mcp/bin"'
    local bin  `"`dir'/`name'"'
    local verfile `"`dir'/VERSION"'

    if "`channel'" != "go" {
        foreach f in `"`bin'"' `"`verfile'"' {
            capture confirm file `"`f'"'
            if !_rc {
                capture erase `"`f'"'
                if !_rc di as text "[Setup] removed server file: `f'"
                else    di as text "[Setup] could not remove server file (it may be running): `f'"
            }
        }
        exit
    }

    * 판 비교 — 받는 곳의 VERSION 과 깔린 VERSION
    tempfile vnew
    capture copy `"`base'/VERSION"' `"`vnew'"', replace
    if _rc {
        di as text "[Setup] Could not check the server version (check internet) - server file left as is."
        exit
    }
    local want ""
    local have ""
    tempname fh
    file open `fh' using `"`vnew'"', read text
    file read `fh' want
    file close `fh'
    capture confirm file `"`verfile'"'
    if !_rc {
        file open `fh' using `"`verfile'"', read text
        file read `fh' have
        file close `fh'
    }
    local want = strtrim(`"`want'"')
    local have = strtrim(`"`have'"')
    capture confirm file `"`bin'"'
    if !_rc & `"`want'"' == `"`have'"' {
        di as text "[Setup] Server - up to date (`have')"
    }
    else {
        capture mkdir `"`home'/.stata_mcp"'
        capture mkdir `"`dir'"'
        di as text "[Setup] Downloading server: `name' (`want') ..."
        * 임시 이름으로 받아 "install" 로 한 번 실행한다 — 실행 파일이 고정 자리에 자신을 앉히고 VERSION 을 자기 판으로 적는다.
        *   · 판 표시를 실행 파일이 직접 적으므로, 받은 파일과 VERSION 이 어긋나지 않는다 (배포 직후에는 파일마다 반영 시각이 다르다)
        *   · Windows 에서 서버가 실행 중이어도 실행 파일 쪽이 옛 것을 비켜 놓고 교체한다
        local newf = cond(`win', `"`dir'/stata-mcp-server-new.exe"', `"`dir'/stata-mcp-server-new"')
        * 실행 파일은 GitHub Releases 첨부(판 태그)에서 — mcp_stage 와 같은 주소 규칙
        mcp_stage, asset base(`"`base'"') ver(`"`want'"')
        capture copy `"`r(url)'/`name'"' `"`newf'"', replace
        if _rc {
            di as error "[Setup] Could not download the server (rc=`=_rc') - check internet/firewall or write permission on `dir', then retry: mcp_setup, server"
            di as error "        Even so, the plugin starts the server when Claude is opened."
            exit
        }
        if `win' {
            winexec "`newf'" install
            sleep 2500
        }
        else {
            quietly shell chmod +x "`newf'"
            quietly shell "`newf'" install
        }
        capture erase `"`newf'"'
        local got ""
        capture confirm file `"`verfile'"'
        if !_rc {
            file open `fh' using `"`verfile'"', read text
            file read `fh' got
            file close `fh'
        }
        local got = strtrim(`"`got'"')
        capture confirm file `"`bin'"'
        if _rc {
            di as error "[Setup] Could not place the server at `bin' - antivirus may have blocked it, or no write permission."
            di as error "        Even so, the plugin starts the server when Claude is opened."
            exit
        }
        di as text "[Setup] Server -> " as result `"`bin'"' as text " (`got')"
        if `"`got'"' != `"`want'"' {
            di as text "        The downloaded file is version `got' (a new release can take a few minutes to appear) - download again later: {stata mcp_setup, server:mcp_setup, server}"
        }
    }

    * Go 서버 채널에 남은 것 정리 — 정식에서 넘어온 서버 jar · 이전 베타가 ado 폴더에 두던 실행 파일
    capture findfile stata-mcp-server.jar
    if !_rc {
        capture erase `"`r(fn)'"'
        if !_rc di as text "[Setup] removed leftover server jar"
    }
    foreach f in stata-mcp-server stata-mcp-server.exe {
        capture erase `"`c(sysdir_plus)'s/`f'"'
    }
end

* 연결 — 서버 + 드론 기동 / reset / shutdown (구 mcp_connect 본체, v0.3.15 에서 옮김)
* 연결 상태 · 설정 · 로그 — 보여 주기만 한다 (아무것도 바꾸지 않고, 드론 jar 도 새로 올리지 않는다).
* 연결할 때의 결과 창을 한 줄로 줄이면서 포트 · 주소 · 변수 창 링크를 여기로 옮겼다.
cap program drop _mcp_setup_status
program _mcp_setup_status
    version 17.0
    syntax [, BASE(string) BRIDGEPORT(integer 8080) BRIEF]
    * brief = 연결 직후 mcp_setup 이 부를 때 — 연결 묶음의 줄만 낸다 (제목 · 설정 · 로그 없이)

    * 홈 폴더 — 환경 변수 대신 ~ 로 가서 읽는다 (_mcp_setup_server 와 같은 이유)
    local old `"`c(pwd)'"'
    quietly cd ~
    local home `"`c(pwd)'"'
    quietly cd `"`old'"'
    local cfg `"`home'/.stata_mcp"'
    local win = "`c(os)'" == "Windows"

    * ── 서버 — 상태 주소를 Stata 의 copy 로 읽는다 (외부 도구 없이. 꺼져 있으면 바로 실패한다) ──
    local srun 0
    local sver ""
    tempfile st
    local t1 = c(timeout1)
    local t2 = c(timeout2)
    quietly set timeout1 2
    quietly set timeout2 2
    capture copy "http://127.0.0.1:`bridgeport'/status" `"`st'"', replace
    local rc = _rc
    quietly set timeout1 `t1'
    quietly set timeout2 `t2'
    if !`rc' {
        tempname fh
        capture file open `fh' using `"`st'"', read text
        if !_rc {
            file read `fh' line
            capture file close `fh'
            if strpos(`"`macval(line)'"', "running") local srun 1
            if regexm(`"`macval(line)'"', `""version":"([^"]*)""') local sver = regexs(1)
        }
    }

    * ── 드론 — 이 세션에 이미 올라와 있을 때만 묻는다. 여기서 jar 를 새로 올리면 그 뒤 mcp_setup, update 가 막힌다 ──
    local mcpd_run 0
    if "$MCP_DRONE_LOADED" == "1" {
        capture javacall com.stata_mcp.drone.StataDrone status, classpath(`"$MCP_JAR"')
    }

    * ── 설정 ──
    local props `"`cfg'/stata_mcp.properties"'
    local upd "on"
    local wd "on"
    local grace "1"
    capture confirm file `"`props'"'
    if _rc local props "(none yet)"
    else {
        tempname pf
        capture file open `pf' using `"`props'"', read text
        if !_rc {
            file read `pf' line
            while r(eof) == 0 {
                local l = strtrim(`"`macval(line)'"')
                local eq = strpos(`"`l'"', "=")
                if `eq' > 0 & substr(`"`l'"', 1, 1) != "#" {
                    local k = strtrim(substr(`"`l'"', 1, `eq' - 1))
                    local v = strlower(strtrim(subinstr(substr(`"`l'"', `eq' + 1, .), `"""', "", .)))
                    if "`k'" == "UPDATE_CHECK" & inlist("`v'", "off", "false", "0") local upd "off"
                    if "`k'" == "stata.mcp.watchdog.enabled" & inlist("`v'", "false", "off", "0") local wd "off"
                    if "`k'" == "stata.mcp.watchdog.grace-seconds" & "`v'" != "" local grace "`v'"
                }
                file read `pf' line
            }
            capture file close `pf'
        }
    }
    if "`wd'" == "on" local wd "on (`grace's)"

    * ── 출력 ──
    local url "http://127.0.0.1:`bridgeport'"
    local guide "https://mhjung0822.github.io/stata-mcp/guide/"
    local news "https://mhjung0822.github.io/stata-mcp/news/"   // 버전별 바뀐 것 · 공지 (한 페이지)
    local in "    "
    local c 20
    if "`brief'" != "" {
        local in "  "
        local c 18
    }
    else {
        di as text "[Stata-MCP] Status"
        di as text ""
        di as text "  Connection"
    }
    if "`brief'" != "" di as text ""
    if `srun' {
        local sline "running"
        if "`sver'" != "" local sline "`sline' · v`sver'"
        di as text `"`in'Server{col `c'}`sline' · `url'"'
    }
    else di as text `"`in'Server{col `c'}not running (`url')"'
    if "`mcpd_run'" == "1" {
        di as text `"`in'Drone{col `c'}running · v`mcpd_ver' · port `mcpd_port'"'
    }
    else di as text `"`in'Drone{col `c'}this Stata is not connected - {stata mcp_setup:mcp_setup}"'
    if `srun' {
        * 스트림(streamable HTTP) MCP 주소 — 브릿지 없이 직접 붙는 클라이언트용. 브라우저로 여는 주소가 아니라 링크로 만들지 않는다
        di as text `"`in'MCP endpoint{col `c'}`url'/mcp"'
        di as text `"`in'Vars page{col `c'}{browse "`url'/vars":`url'/vars}"'
        di as text `"`in'Push app{col `c'}{browse "`url'/pushes":`url'/pushes}"'
    }
    di as text `"`in'Guide{col `c'}{browse "`guide'":`guide'}"'
    * 소식 페이지는 상태 화면에만 — 연결할 때는 새 글이 있을 때 드론이 구분선 아래에 낸다
    if "`brief'" == "" di as text `"`in'News{col `c'}{browse "`news'":`news'}"'
    if "`brief'" != "" exit

    * ── 업데이트 — 깔린 판 · 받아 두고 아직 안 깐 판 · 되돌릴 판 · 서버/드론 판 (~/.stata_mcp/pkg) ──
    * 업데이트 · 재시작 · 되돌리기 뒤에 이 칸 하나로 제대로 됐는지 본다.
    mcp_path
    local pkgd `"`r(pkg)'"'
    local ubin `"`r(bin)'"'
    foreach k in CURRENT STAGED PREV BASE {
        local u`k' ""
        tempname uf
        capture file open `uf' using `"`pkgd'/`k'"', read text
        if !_rc {
            file read `uf' u`k'
            capture file close `uf'
        }
        local u`k' = strtrim(`"`u`k''"')
    }
    if `"`uCURRENT'"' == "" {
        capture file open `uf' using `"`ubin'/VERSION"', read text
        if !_rc {
            file read `uf' uCURRENT
            capture file close `uf'
        }
        local uCURRENT = strtrim(`"`uCURRENT'"')
    }
    * 받아 둔 판은 다 받은 것(READY)만
    if `"`uSTAGED'"' != "" {
        capture confirm file `"`pkgd'/`uSTAGED'/READY"'
        if _rc local uSTAGED ""
    }
    local chan ""
    if strpos(`"`uBASE'"', "/stata-mcp-dev/")         local chan " (beta)"
    else if strpos(`"`uBASE'"', "/stata-mcp-stable/") local chan " (stable)"
    else if strpos(`"`uBASE'"', "/stata-mcp/")        local chan " (official)"
    di as text ""
    di as text "  Update"
    if `"`uCURRENT'"' != "" di as text `"    Installed{col 20}v`uCURRENT'`chan'"'
    else                    di as text `"    Installed{col 20}-"'
    if `"`uSTAGED'"' != "" di as text `"    Downloaded{col 20}v`uSTAGED' - restart Stata, then run mcp_setup to apply"'
    else                   di as text `"    Downloaded{col 20}-"'
    if `"`uPREV'"' != ""   di as text `"    Previous{col 20}v`uPREV' · {stata mcp_setup, rollback:mcp_setup, rollback}"'
    else                   di as text `"    Previous{col 20}-"'
    local sd "v`sver' / "
    if `"`sver'"' == "" local sd "- / "
    if "`mcpd_run'" == "1" local sd "`sd'v`mcpd_ver'"
    else                   local sd "`sd'-"
    if `"`sver'"' != "" & "`mcpd_run'" == "1" & `"`sver'"' != `"`mcpd_ver'"' local sd "`sd'  (mismatch)"
    di as text `"    Server/Drone{col 20}`sd'"'

    di as text ""
    di as text "  Settings · Logs"
    di as text `"    Settings file{col 20}`props'"'
    di as text `"    Server logs{col 20}`cfg'/server-logs/"'
    if "`mcpd_run'" == "1" di as text `"    Drone log{col 20}`mcpd_log'"'
    * 작업 지침 · 시작 문서 — Claude 의 instruction 도구가 읽고 쓴다 (없으면 서버의 기본 문서, <이름>.off 가 있으면 꺼짐)
    foreach d in instruction start {
        local f "default text"
        capture confirm file `"`cfg'/`d'.md"'
        if !_rc local f `"`cfg'/`d'.md"'
        capture confirm file `"`cfg'/`d'.off"'
        local st = cond(_rc, "on", "off")
        local lbl = cond("`d'" == "instruction", "Instructions", "Start steps")
        di as text `"    `lbl'{col 20}`st' · `f'"'
    }
    di as text `"    Update check{col 20}`upd' · auto-stop `wd'"'
    di as text ""
    di as text "  License"
    di as text "    Free for personal and non-commercial research and education use."
    local lic "https://github.com/mhjung0822/stata-mcp/blob/main/LICENSE"
    di as text `"    Terms{col 20}{browse "`lic'":`lic'}"'
    di as text `"    Contact{col 20}{browse "mailto:mhjung0822@gmail.com":mhjung0822@gmail.com}"'
end

cap program drop _mcp_setup_connect
program _mcp_setup_connect
    version 17.0
    syntax [, RESET SHUTDOWN NAME(string) BRIDGEPORT(integer 8080) DRONEPORT(integer 0)]

    * Windows cmd 는 /dev/null 을 경로로 해석해 명령이 깨짐 → OS 분기 (mcp_server 와 동일)
    local devnul = cond("`c(os)'" == "Windows", "nul", "/dev/null")

    * ─── javapath: Stata 내장 JDK 바이너리 경로 파일 (mcpb 프록시용) ──────
    * Claude Desktop 의 launch 스크립트가 plus/jar/javapath 를 읽어 시스템
    * Java 없이 proxy.jar 를 실행한다. 환경변수는 이미 실행 중인 앱의
    * 프로세스 경계를 못 넘어 파일 채택. 내용이 달라졌을 때만 기록.
    * 개행 없이 1줄 — CRLF 가 섞이면 배치의 set /p 가 \r 를 붙여 경로가 깨짐.
    * 실패는 전부 무해 (프록시가 시스템 java 로 폴백).
    capture {
        local jh = c(java_home)
        if `"`jh'"' != "" {
            local last = substr(`"`jh'"', -1, 1)
            if "`last'" != "/" & "`last'" != "\" local jh `"`jh'/"'
            local jbin ""
            if "`c(os)'" == "Windows" {
                capture confirm file `"`jh'bin\javaw.exe"'
                if !_rc local jbin `"`jh'bin\javaw.exe"'
            }
            else {
                capture confirm file `"`jh'bin/java"'
                if !_rc local jbin `"`jh'bin/java"'
                else {
                    * macOS 번들 레이아웃 (zulu: <home>/Contents/Home/bin/java)
                    capture confirm file `"`jh'Contents/Home/bin/java"'
                    if !_rc local jbin `"`jh'Contents/Home/bin/java"'
                }
            }
            if `"`jbin'"' != "" {
                local jp `"`c(sysdir_plus)'jar/javapath"'
                local cur ""
                tempname jfh
                capture file open `jfh' using `"`jp'"', read text
                if !_rc {
                    file read `jfh' cur
                    capture file close `jfh'
                }
                if `"`macval(cur)'"' != `"`jbin'"' {
                    quietly {
                        file open `jfh' using `"`jp'"', write text replace
                        file write `jfh' `"`jbin'"'
                        file close `jfh'
                    }
                }
            }
        }
    }

    * ─── 드론 jar — 고정 자리(~/.stata_mcp/bin). 이 세션이 처음 정한 경로를 계속 쓴다($MCP_JAR) ──
    * 경로 문자열이 바뀌면 javacall 이 다른 클래스 로더 = 다른 드론으로 본다.
    if `"$MCP_JAR"' == "" {
        mcp_path
        capture confirm file `"`r(bin)'/stata-drone.jar"'
        if _rc & "`shutdown'" == "" & "$MCP_DRONE_LOADED" != "1" {
            * 0.14.1 까지는 드론이 PLUS 에 있었다 — 고정 자리로 한 번 받아 온다 (서버 · help DB 도 판이 다르면 같이).
            * 못 받으면(오프라인) 옛 자리의 드론으로 연결한다.
            if substr("`c(locale_ui)'", 1, 2) == "ko" di as text "[Setup] 드론을 " as result `"`r(bin)'"' as text " 로 옮깁니다 (한 번만) ..."
            else di as text "[Setup] Moving the drone to " as result `"`r(bin)'"' as text " (one time) ..."
            capture noisily mcp_stage, get
            if r(ok) == 1 capture noisily mcp_stage, apply bridgeport(`bridgeport')
            mcp_path
        }
        global MCP_JAR `"`r(jar)'"'
    }

    * ─── shutdown: 이 Stata 의 드론 종료 ───────────────────────────────────
    * 서버는 끄지 않는다 — 다른 Stata 가 붙어 있을 수 있음. 마지막 Stata 가 빠지면
    * 서버가 유예 후 스스로 종료한다.
    if "`shutdown'" != "" {
        di as text "[Drone] Shutdown requested..."
        capture javacall com.stata_mcp.drone.StataDrone stop, classpath(`"$MCP_JAR"')
        exit
    }

    * ─── Java 버전 체크 — 드론(javacall)·서버(Spring Boot 3) 모두 17+ 필요 ──
    * Stata 번들 JDK 가 17 미만(업데이트 안 된 구버전 설치본)이면 기동 전에 중단.
    * 드론은 Stata JVM 에서만 돌 수 있어 별도 JDK 설치로는 해결 불가 → Stata 업데이트 안내.
    * c(java_version) 이 비어 있으면(JVM 미초기화 등) 판정 없이 통과.
    local jv `"`c(java_version)'"'
    if `"`jv'"' != "" {
        gettoken jmaj jrest : jv, parse(".")
        if "`jmaj'" == "1" {
            * 1.8.0_x 형식
            gettoken dot jrest : jrest, parse(".")
            gettoken jmaj : jrest, parse(".")
        }
        capture confirm integer number `jmaj'
        if !_rc {
            if `jmaj' < 17 {
                di as error "[Stata-MCP] Stata's Java is `jv' - Java 17 or later is required."
                di as text  "  Update Stata, then restart it: {stata update all:update all}"
                exit 198
            }
        }
    }

    * ─── reset: 둘 다 끄고 다시 시작 ──────────────────────────────────────
    if "`reset'" != "" {
        capture javacall com.stata_mcp.drone.StataDrone stop, classpath(`"$MCP_JAR"')
        * 서버 재시작은 붙은 Stata 가 이 세션뿐일 때만 (다른 Stata 연결을 끊지 않게)
        _mcp_others, bridgeport(`bridgeport')
        if r(n) == 0 capture mcp_server, stop bridgeport(`bridgeport')
        sleep 1500
    }

    * ─── 받는 주소(채널) 기록 — 드론의 업데이트 확인이 이 채널의 VERSION 을 본다 (UpdateCheck.versionUrl) ──
    * 받을 때(mcp_stage, get)도 적지만, 옛 판에서 넘어온 첫 업데이트는 옛 받기 코드가 돌아 안 적힌다.
    * 연결 때 지금 깔린 ado 의 주소로 맞춰 두면 그 한 번을 더 받지 않아도 된다. 바뀌었을 때만 쓴다.
    mcp_path
    local pkgd `"`r(pkg)'"'
    local mybase `"`r(base)'"'
    local curb ""
    tempname bfh
    capture file open `bfh' using `"`pkgd'/BASE"', read text
    if !_rc {
        file read `bfh' curb
        capture file close `bfh'
    }
    if `"`curb'"' != `"`mybase'"' {
        capture mkdir `"`r(dir)'"'
        capture mkdir `"`pkgd'"'
        capture quietly {
            file open `bfh' using `"`pkgd'/BASE"', write text replace
            file write `bfh' `"`mybase'"' _n
            file close `bfh'
        }
    }

    * ─── 옛 서버 바꾸기 — 도는 서버의 판이 고정 자리의 판과 다르면 (업데이트 · 되돌리기 뒤) ──────────
    * 붙은 Stata 가 없을 때만 끄고, 아래 mcp_server 가 새 파일로 띄운다. Claude 는 브릿지가 새 서버에 다시 붙는다 (실측 ✓).
    * 다른 Stata 가 붙어 있으면 그 연결을 끊지 않는다 — 다음 연결 때 다시 견준다.
    local uko = substr("`c(locale_ui)'", 1, 2) == "ko"
    * 드론의 업데이트 안내(UpdateCheck)도 같은 언어로 — 드론은 c() 를 직접 못 읽어 전역 매크로로 넘긴다
    global MCP_UI_LANG "`c(locale_ui)'"
    if "`reset'" == "" & "$MCP_DRONE_LOADED" != "1" {
        _mcp_setup_srvver, bridgeport(`bridgeport')
        local sver `"`r(ver)'"'
        if `"`sver'"' != "" {
            mcp_path
            local have ""
            tempname vfh
            capture file open `vfh' using `"`r(bin)'/VERSION"', read text
            if !_rc {
                file read `vfh' have
                capture file close `vfh'
            }
            local have = strtrim(`"`have'"')
            if `"`have'"' != "" & `"`have'"' != `"`sver'"' {
                _mcp_others, bridgeport(`bridgeport')
                if r(n) == 0 {
                    capture mcp_server, stop bridgeport(`bridgeport')
                    sleep 1500
                    if `uko' di as text "[Stata-MCP] 서버 v`sver' -> v`have' (Claude 는 스스로 다시 연결합니다)"
                    else     di as text "[Stata-MCP] Server v`sver' -> v`have' (Claude reconnects by itself)"
                }
                else {
                    if `uko' di as text "[Stata-MCP] 서버 v`sver' 를 그대로 둡니다 - 다른 Stata 가 연결돼 있습니다 (그 Stata 를 닫으면 v`have' 로 뜹니다)"
                    else     di as text "[Stata-MCP] Server v`sver' kept - another Stata is connected (v`have' starts after it closes)"
                }
            }
        }
    }

    * ─── 결과 창에는 한 줄만: "[Stata-MCP] Connecting .... done" + 연결 묶음 ───────────────
    * 단계가 끝날 때마다 점 하나 — 서버 띄우기 · 서버 준비 대기는 여기서, 드론 기동 · 서버에 알림은 드론이 찍고
    * " 완료" 로 줄을 닫는다. 포트 · 주소 같은 자세한 것은 mcp_setup, status.
    * 새 버전 · 새 소식 · 공지가 있으면 드론이 그 아래에 건마다 한 줄로 낸다 (UpdateCheck.reportLines).
    di as text "[Stata-MCP] Connecting " _continue

    * ─── 서버 먼저 띄움 (mcp_server 가 idempotency 처리) ──────────────────
    mcp_server, bridgeport(`bridgeport') brief
    di as text "." _continue

    * 서버 준비 대기
    sleep 2000
    di as text "." _continue

    * ─── 드론 시작 (이 Stata 에서 이미 떠있으면 skip) ──────────────────────
    * 포트 응답으로 판정하면 다른 Stata 창의 드론을 자기 것으로 오인한다 (Windows 다중 창)
    * → 이 JVM 안의 드론 상태를 직접 묻는다.
    * 이 세션에 드론 jar 가 로드됨 — 이후 받아 둔 업데이트는 이 세션에서 덮어쓰지 않는다 (재시작 뒤 첫 mcp_setup 이)
    * (Windows 는 파일 잠금, Mac 은 실행 중 JVM 의 jar 를 덮어쓰면 깨짐). 정책 차단돼도 로드는 됨
    global MCP_DRONE_LOADED 1
    capture javacall com.stata_mcp.drone.StataDrone running, classpath(`"$MCP_JAR"')
    local drone_up = (_rc == 0)

    if `drone_up' {
        di as text " done"
    }
    else {
        * droneport 0 = 드론이 8001 부터 빈 포트를 고른다
        capture noisily javacall com.stata_mcp.drone.StataDrone start, ///
            args("`bridgeport'" "`droneport'" `"`name'"') classpath(`"$MCP_JAR"')
        if _rc == 690 {
            * 원격 정책 차단 (StataDrone.RC_BLOCKED — 제공 종료·강제 업데이트).
            * 안내는 드론이 출력했다. 다른 Stata 가 없으면 먼저 띄운 서버까지 내리고 오류 없이 끝낸다.
            _mcp_others, bridgeport(`bridgeport')
            if r(n) == 0 capture mcp_server, stop bridgeport(`bridgeport')
            exit
        }
        if _rc exit _rc
    }

    * ─── 연결 묶음(서버 · 드론 · 변수 창 · push 앱 · 사용법) — 그 아래에 새 버전 · 새 소식 · 공지 ──
    * 안내는 방금 연결했을 때만 (이미 연결된 Stata 에서 다시 치면 묶음만).
    _mcp_setup_status, bridgeport(`bridgeport') brief
    if !`drone_up' capture noisily javacall com.stata_mcp.drone.StataDrone news, classpath(`"$MCP_JAR"')

    * ─── help DB 선체크 — 없으면 1회 제안 ──────────────────────────────────
    * 거절하면 마커 파일을 남겨 매 연결마다 묻지 않는다. 나중엔 mcp_setup, updatedb.
    * 연결 자체는 이미 끝난 뒤라 다운로드 실패/거절이 연결을 막지 않는다.
    * 콘솔 Stata 는 건너뜀 — 서버가 띄운 콘솔은 입력이 없어 _request 에서 영원히 멈춘다
    mcp_path
    local hbin `"`r(bin)'"'
    local hskip `"`r(dir)'/helpdb_skip"'
    capture confirm file `"`hbin'/help_index_v2.json"'
    if _rc & "`c(console)'" != "console" {
        capture confirm file `"`hskip'"'
        if _rc {
            di as text "[Setup] The help DB is not installed (~32MB, one time)."
            di as text "        Type y to download now, or just press Enter to skip:"
            display _request(mcpyn)
            local yn = lower(strtrim(`"$mcpyn"'))
            capture macro drop mcpyn
            if "`yn'" == "y" {
                capture noisily mcp_setup, updatedb
                capture quietly mcp_menu, install
            }
            else {
                tempname sfh
                capture quietly {
                    file open `sfh' using `"`hskip'"', write text replace
                    file write `sfh' "skip"
                    file close `sfh'
                }
                di as text "[Setup] Skipped - to download later: {stata mcp_setup, updatedb:mcp_setup, updatedb}"
            }
        }
    }

end

* 서버에 붙은 "다른" Stata 수 → r(n). 서버가 없거나 응답이 없으면 0.
cap program drop _mcp_others
program _mcp_others, rclass
    syntax , BRIDGEPORT(integer)
    * Stata 의 copy 로 묻는다 (curl 없이) — 이 세션의 드론을 이미 내렸거나 아직 안 올렸으면 남은 수 = 다른 Stata 수
    mcp_stage, others bridgeport(`bridgeport')
    return scalar n = r(n)
end

* 도는 서버의 판 → r(ver) (서버가 없거나 못 읽으면 "")
cap program drop _mcp_setup_srvver
program _mcp_setup_srvver, rclass
    syntax , BRIDGEPORT(integer)
    local ver ""
    tempfile st
    local t1 = c(timeout1)
    local t2 = c(timeout2)
    quietly set timeout1 1
    quietly set timeout2 1
    capture copy "http://127.0.0.1:`bridgeport'/status" `"`st'"', replace
    local rc = _rc
    quietly set timeout1 `t1'
    quietly set timeout2 `t2'
    if !`rc' {
        tempname fh
        capture file open `fh' using `"`st'"', read text
        if !_rc {
            file read `fh' line
            capture file close `fh'
            if regexm(`"`macval(line)'"', `""version":"([^"]*)""') local ver = regexs(1)
        }
    }
    return local ver `"`ver'"'
end

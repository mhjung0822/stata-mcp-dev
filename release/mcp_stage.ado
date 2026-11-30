*! mcp_stage  v0.1.0  30nov2026
*!
*! Stata-MCP 업데이트 — 받아 두기 · 덮어쓰기 · 되돌리기. mcp_setup 이 부른다 (직접 칠 일은 없다).
*!
*!   mcp_stage, get [base(url)]   새 판을 ~/.stata_mcp/pkg/<판>/ 에 받아 둔다. 쓰는 파일은 건드리지 않아 연결 중에도 된다.
*!                                다 받은 뒤에만 READY · STAGED 를 적는다 (받다 끊긴 판은 덮어쓰지 않는다).
*!   mcp_stage, apply             받아 둔 판(STAGED)을 제자리에 덮어쓴다 — 이 세션에 드론이 올라오기 전에만 부를 것.
*!                                ado = net install(from 그 폴더) · 드론 jar = 고정 자리로 copy · 서버 = 그 실행 파일의 install
*!                                · help DB(바뀐 판만 받아 둠). 된 것은 표시(DONE_*)하고 안 된 것은 남겨 다음 mcp_setup 이 다시 한다.
*!                                다 되면 CURRENT ← 그 판, PREV ← 지난 판. r(applied)=1 이면 ado 가 바뀌었다 (부른 쪽이 프로그램을 내린다).
*!   mcp_stage, others            서버에 붙은 Stata 수 → r(n) (Stata 의 copy 로 — curl 없이)
*!   mcp_stage, clear [keep(판)]  업데이트 기록을 비운다 — 받아 둔 판 · 이전 판 보관본 · CURRENT · PREV (keep 판의 폴더와
*!                                STAGED 는 남김). 깔린 프로그램(ado · 드론 · 서버)과 BASE 는 건드리지 않는다.
*!   mcp_stage, trkclean [trk()]  stata.trk 의 stata-mcp 기록 중복 정리 — 마지막(최신) 한 건만 남김 (파일은 그대로)
*!   mcp_stage, rollback          지난 판(PREV)을 다시 받아 둔 상태로 — 덮어쓰기는 apply 가 같은 길로 (서버는 늘 install --force).
*!
*! 드론 jar · 서버 실행 파일은 저장소가 아니라 GitHub Releases 첨부(판마다 태그)에서 받는다 — 판마다 주소가 따로라
*! 배포 직후 파일마다 반영 시각이 달라 섞여 받히는 일이 없고, 저장소 기록에 실행 파일이 쌓이지 않는다.
*! 드론 jar 는 다른 Stata 가 붙어 있으면 덮어쓰지 않는다 — Windows 는 잠겨 실패하고, Mac 은 덮어써지지만 그 Stata 의 드론이 깨진다.
*! ado 는 언제 덮어도 된다 (이미 올라온 프로그램은 메모리에 있다). 서버는 실행 중이어도 install 이 비켜 놓고 바꾼다.

cap program drop mcp_stage
program mcp_stage, rclass
    version 17.0
    syntax [, GET APPLY ROLLBACK OTHERS ASSET CLEAR TRKCLEAN SKIPSTAGED KEEP(string) BASE(string) VER(string) TRK(string) BRIDGEPORT(integer 8080)]
    if "`trkclean'" != "" {
        _mcp_stage_trkclean, trk(`"`trk'"')
        return add
    }
    else if "`clear'" != "" {
        _mcp_stage_clear, keep(`"`keep'"')
        return add
    }
    else if "`asset'" != "" {
        _mcp_stage_asset, base(`"`base'"') ver(`"`ver'"')
        return add
    }
    else if "`others'" != "" {
        _mcp_stage_others, bridgeport(`bridgeport')
        return add
    }
    else if "`get'" != "" {
        _mcp_stage_get, base(`"`base'"') `skipstaged'
        return add
    }
    else if "`apply'" != "" {
        _mcp_stage_apply, bridgeport(`bridgeport')
        return add
    }
    else if "`rollback'" != "" {
        _mcp_stage_rollback
        return add
    }
end

* ─── 받아 두기 ────────────────────────────────────────────────────────────
cap program drop _mcp_stage_get
program _mcp_stage_get, rclass
    syntax [, BASE(string) SKIPSTAGED]
    local ko = substr("`c(locale_ui)'", 1, 2) == "ko"   // Stata 화면 언어가 한국어면 업데이트 안내를 한글로
    return scalar ok = 0
    mcp_path
    if `"`base'"' == "" local base `"`r(base)'"'
    local dir `"`r(dir)'"'
    local bin `"`r(bin)'"'
    local name "`r(name)'"
    local pkg `"`r(pkg)'"'
    capture mkdir `"`dir'"'
    capture mkdir `"`pkg'"'

    * 판 — 받는 곳의 VERSION (서버 실행 파일의 판 = 이 묶음의 판)
    tempfile vf
    capture copy `"`base'/VERSION"' `"`vf'"', replace
    if _rc {
        if `ko' di as error "[Setup] 받는 곳에 연결하지 못했습니다 (rc=`=_rc') - 인터넷 · 방화벽을 확인한 뒤 다시: mcp_setup, update"
        else    di as error "[Setup] Could not reach the download site (rc=`=_rc') - check internet/firewall, then retry: mcp_setup, update"
        exit
    }
    _mcp_stage_rd `"`vf'"'
    local ver `"`r(v)'"'
    if !regexm(`"`ver'"', "^[0-9A-Za-z.-]+$") {
        di as error `"[Setup] Unexpected version text from the download site: `ver'"'
        exit
    }
    local d `"`pkg'/`ver'"'
    * skipstaged (mcp_setup, update 만 넘긴다): 같은 판을 이미 다 받아 두고 아직 덮어쓰지 않았으면 다시 받지 않는다 —
    * 다시 받다 끊기면 받아 둔 것까지 무효가 되던 빈틈. 재시작 안내는 부른 쪽(mcp_setup_main)이 이어서 낸다.
    * install · install clear · 0.14.1 에서 넘어올 때는 넘기지 않아 늘 전부 받는다.
    if "`skipstaged'" != "" {
        _mcp_stage_rd `"`pkg'/STAGED"'
        if `"`r(v)'"' == `"`ver'"' {
            capture confirm file `"`d'/READY"'
            if !_rc {
                if `ko' di as text "[Setup] v`ver' 는 이미 받아 두었습니다 (다시 받지 않음)"
                else    di as text "[Setup] v`ver' is already downloaded (not downloading again)"
                return scalar ok = 1
                return local ver `"`ver'"'
                exit
            }
        }
    }
    capture mkdir `"`d'"'
    foreach m in READY DONE_ADO DONE_JAR DONE_SERVER DONE_HELPDB FORCE {
        capture erase `"`d'/`m'"'
    }
    if `ko' di as text "[Setup] v`ver' 받는 중 ..."
    else    di as text "[Setup] Downloading v`ver' ..."

    local failed ""
    * ado — pkg 목록대로 (net install 이 이 폴더를 출처로 쓴다)
    foreach f in stata-mcp.pkg stata.toc {
        capture copy `"`base'/`f'"' `"`d'/`f'"', replace
        if _rc & "`f'" == "stata-mcp.pkg" local failed "`failed' `f'"
    }
    local list ""
    capture confirm file `"`d'/stata-mcp.pkg"'
    if !_rc {
        tempname fh
        file open `fh' using `"`d'/stata-mcp.pkg"', read text
        file read `fh' line
        while r(eof) == 0 {
            if substr(`"`macval(line)'"', 1, 2) == "F " {
                local fn = strtrim(substr(`"`macval(line)'"', 3, .))
                local list `list' `fn'
            }
            file read `fh' line
        }
        file close `fh'
    }
    foreach f in `list' {
        capture copy `"`base'/`f'"' `"`d'/`f'"', replace
        if _rc local failed "`failed' `f'"
    }
    * 드론 jar · 서버 실행 파일 (이 OS 것) — GitHub Releases 첨부(판마다 태그)에서. 고정 자리로 간다.
    * 받는 주소가 github raw 가 아니면(로컬 시험 폴더 등) 같은 폴더에서.
    _mcp_stage_asset, base(`"`base'"') ver(`"`ver'"')
    local aurl `"`r(url)'"'
    foreach f in stata-drone.jar `name' {
        capture copy `"`aurl'/`f'"' `"`d'/`f'"', replace
        if _rc local failed "`failed' `f'"
    }
    quietly copy `"`vf'"' `"`d'/VERSION"', replace

    * help DB (~32MB) — 깔린 것과 판이 다르거나 빠진 파일이 있을 때만
    local hfiles stata_cmd_index.json stata_help_corpus.jsonl help_index_v2.json help_nodes_v2.jsonl
    tempfile hv
    capture copy `"`base'/HELPDB_VERSION"' `"`hv'"', replace
    if !_rc {
        _mcp_stage_rd `"`hv'"'
        local hwant `"`r(v)'"'
        _mcp_stage_rd `"`bin'/HELPDB_VERSION"'
        local hhave `"`r(v)'"'
        local allthere 1
        foreach f of local hfiles {
            capture confirm file `"`bin'/`f'"'
            if _rc local allthere 0
        }
        if `"`hwant'"' != `"`hhave'"' | !`allthere' {
            if `ko' di as text "[Setup] help DB 받는 중 (~32MB) ..."
            else    di as text "[Setup] Downloading help DB (~32MB) ..."
            local hfail 0
            foreach f of local hfiles {
                capture copy `"`base'/`f'"' `"`d'/`f'"', replace
                if _rc {
                    local failed "`failed' `f'"
                    local hfail 1
                }
            }
            if !`hfail' quietly copy `"`hv'"' `"`d'/HELPDB_VERSION"', replace
        }
    }

    if `"`failed'"' != "" {
        if `ko' di as error "[Setup] 받기 실패:`failed' - 인터넷 · 방화벽을 확인한 뒤 다시: mcp_setup, update"
        else    di as error "[Setup] Download failed:`failed' - check internet/firewall, then retry: mcp_setup, update"
        exit
    }
    * 받은 서버 실행 파일에 판을 묻는다 — VERSION 과 다르면 배포가 아직 반영 중이다.
    * 받는 곳(GitHub raw)은 파일마다 반영 시각이 달라 배포 직후 몇 분은 VERSION 과 실행 파일이 다른 판일 수 있다
    * (11-30 실측: VERSION …1327 + 실행 파일 …1328 → 덮어쓰기가 영영 미완료). 판을 못 읽으면 막지 않는다.
    tempfile sv
    local sexe `"`d'/`name'"'
    if "`c(os)'" != "Windows" quietly shell chmod +x "`sexe'"
    quietly shell "`sexe'" version > "`sv'"
    _mcp_stage_rd `"`sv'"'
    local sgot `"`r(v)'"'
    if `"`sgot'"' != "" & `"`sgot'"' != `"`ver'"' {
        if `ko' {
            di as error "[Setup] 받는 곳이 아직 새 판으로 바뀌는 중입니다 (VERSION v`ver', 서버 v`sgot')."
            di as error "        몇 분 뒤 다시: mcp_setup, update"
        }
        else {
            di as error "[Setup] The download site is still updating (VERSION v`ver', server v`sgot')."
            di as error "        Try again in a few minutes: mcp_setup, update"
        }
        exit
    }
    _mcp_stage_wr `"`d'/READY"' `"`ver'"'
    _mcp_stage_wr `"`pkg'/STAGED"' `"`ver'"'
    * 받는 주소 — 드론의 업데이트 확인이 이 채널(정식 · 베타 · 보관본)의 VERSION 을 보게 (UpdateCheck.versionUrl)
    _mcp_stage_wr `"`pkg'/BASE"' `"`base'"'
    return scalar ok = 1
    return local ver `"`ver'"'
end

* ─── 덮어쓰기 ─────────────────────────────────────────────────────────────
cap program drop _mcp_stage_apply
program _mcp_stage_apply, rclass
    syntax [, BRIDGEPORT(integer 8080)]
    local ko = substr("`c(locale_ui)'", 1, 2) == "ko"   // Stata 화면 언어가 한국어면 업데이트 안내를 한글로
    return scalar applied = 0
    mcp_path
    local dir `"`r(dir)'"'
    local bin `"`r(bin)'"'
    local name "`r(name)'"
    local pkg `"`r(pkg)'"'
    _mcp_stage_rd `"`pkg'/STAGED"'
    local ver `"`r(v)'"'
    if `"`ver'"' == "" exit
    local d `"`pkg'/`ver'"'
    capture confirm file `"`d'/READY"'
    if _rc {
        capture erase `"`pkg'/STAGED"'
        exit
    }
    local win = "`c(os)'" == "Windows"
    _mcp_stage_others, bridgeport(`bridgeport')
    local others = r(n)
    local pending ""
    local applied 0
    capture mkdir `"`dir'"'
    capture mkdir `"`bin'"'

    * ado — 언제 덮어도 된다
    capture confirm file `"`d'/DONE_ADO"'
    if _rc {
        capture quietly net install stata-mcp, from(`"`d'"') replace
        local rc = _rc
        if !`rc' {
            _mcp_stage_wr `"`d'/DONE_ADO"' ok
            local applied 1
            * net install 이 stata-mcp 기록을 하나 더 쌓았다 — 최신 한 건만 남긴다
            capture _mcp_stage_trkclean
        }
        else local pending `"`pending' ado(rc=`rc')"'
    }

    * 드론 jar — 다른 Stata 가 붙어 있으면 미룬다
    capture confirm file `"`d'/DONE_JAR"'
    if _rc {
        if `others' > 0 local pending `"`pending' drone(another Stata is connected)"'
        else {
            local ok 0
            capture copy `"`d'/stata-drone.jar"' `"`bin'/stata-drone.jar"', replace
            if !_rc {
                quietly checksum `"`d'/stata-drone.jar"'
                local c1 "`r(checksum)'-`r(filelen)'"
                capture quietly checksum `"`bin'/stata-drone.jar"'
                if !_rc & "`r(checksum)'-`r(filelen)'" == "`c1'" local ok 1
            }
            if `ok' _mcp_stage_wr `"`d'/DONE_JAR"' ok
            else local pending `"`pending' drone(in use)"'
        }
    }

    * 서버 — 받아 둔 실행 파일이 고정 자리에 자신을 앉히고 VERSION 을 적는다 (Windows 는 실행 중인 것을 비켜 놓고)
    capture confirm file `"`d'/DONE_SERVER"'
    if _rc {
        local src `"`d'/`name'"'
        * 받아 둔 판이 곧 원하는 판이다 (update · rollback 모두) — 깔린 판이 더 높아도 그 판으로.
        * 판 비교로 건너뛰면 VERSION 이 안 맞아 영영 미완료로 남는다 (Windows 시험에서 발견, 11-30)
        local force "--force"
        * shell 은 끝날 때까지 기다린다 (Windows 도 — 출력을 파일로 돌리면 창 없는 실행 파일도 기다림, 실측).
        * 예전의 winexec + 2.5초 대기는 늦으면 옛 VERSION 을 읽었다.
        tempfile io
        if !`win' quietly shell chmod +x "`src'"
        quietly shell "`src'" install `force' > "`io'"
        _mcp_stage_rd `"`bin'/VERSION"'
        local got `"`r(v)'"'
        if `"`got'"' == `"`ver'"' _mcp_stage_wr `"`d'/DONE_SERVER"' ok
        else if `"`got'"' != "" {
            * 받아 둔 실행 파일이 다른 판이다 (옛 받기 코드가 배포 직후에 섞어 받은 것) — 계속 다시 해도 안 맞는다.
            * 대기 자리를 비우고 다시 받게 한다.
            capture erase `"`d'/READY"'
            capture erase `"`pkg'/STAGED"'
            if `ko' {
                di as text "[Stata-MCP] 받아 둔 v`ver' 의 서버가 v`got' 입니다 (받을 때 새 판으로 바뀌는 중이었음)."
                di as text "            다시 받기: {stata mcp_setup, update:mcp_setup, update}"
            }
            else {
                di as text "[Stata-MCP] The downloaded server for v`ver' is v`got' (the release was still updating)."
                di as text "            Download again: {stata mcp_setup, update:mcp_setup, update}"
            }
            return scalar applied = `applied'
            exit
        }
        else local pending `"`pending' server"'
    }

    * help DB — 받아 둔 경우만
    local hfiles stata_cmd_index.json stata_help_corpus.jsonl help_index_v2.json help_nodes_v2.jsonl
    capture confirm file `"`d'/HELPDB_VERSION"'
    if !_rc {
        capture confirm file `"`d'/DONE_HELPDB"'
        if _rc {
            local hok 1
            foreach f of local hfiles {
                capture copy `"`d'/`f'"' `"`bin'/`f'"', replace
                if _rc local hok 0
            }
            if `hok' {
                quietly copy `"`d'/HELPDB_VERSION"' `"`bin'/HELPDB_VERSION"', replace
                _mcp_stage_wr `"`d'/DONE_HELPDB"' ok
            }
            else local pending `"`pending' helpDB"'
        }
    }

    return scalar applied = `applied'
    if `"`pending'"' != "" {
        if `ko' {
            di as text "[Stata-MCP] v`ver' 업데이트가 덜 끝났습니다:`pending'"
            di as text "            다른 Stata 창을 닫은 뒤 {stata mcp_setup:mcp_setup} 을 다시 실행하세요."
        }
        else {
            di as text "[Stata-MCP] Update to v`ver' not finished:`pending'"
            di as text "            Close other Stata windows, then run {stata mcp_setup:mcp_setup} again."
        }
        exit
    }

    * 다 됨 — 판 기록을 넘기고 대기 자리를 비운다 (그 판의 폴더는 다음 되돌리기를 위해 남긴다)
    _mcp_stage_rd `"`pkg'/CURRENT"'
    local cur `"`r(v)'"'
    if `"`cur'"' != "" & `"`cur'"' != `"`ver'"' _mcp_stage_wr `"`pkg'/PREV"' `"`cur'"'
    _mcp_stage_wr `"`pkg'/CURRENT"' `"`ver'"'
    capture erase `"`pkg'/STAGED"'
    foreach m in DONE_ADO DONE_JAR DONE_SERVER DONE_HELPDB FORCE HELPDB_VERSION `hfiles' {
        capture erase `"`d'/`m'"'
    }
    * 지금 판 · 지난 판이 아닌 폴더는 지운다
    _mcp_stage_rd `"`pkg'/PREV"'
    local prev `"`r(v)'"'
    local dl : dir `"`pkg'"' dirs "*"
    foreach x of local dl {
        if `"`x'"' != `"`ver'"' & `"`x'"' != `"`prev'"' _mcp_stage_rmdir `"`pkg'/`x'"'
    }
    * 옛 자리(PLUS jar/, 0.14.1 까지)의 드론 jar · help DB — 새 자리에 다 있을 때만 지운다
    capture confirm file `"`bin'/stata-drone.jar"'
    if !_rc capture erase `"`c(sysdir_plus)'jar/stata-drone.jar"'
    capture confirm file `"`bin'/help_index_v2.json"'
    if !_rc {
        foreach f in `hfiles' HELPDB_VERSION {
            capture erase `"`c(sysdir_plus)'jar/`f'"'
        }
    }
    * 레거시 정리 (0.14.2) — 옛 자리의 표시 · 설정과 더는 안 쓰는 표시 파일
    *   plus/jar/stata_mcp.properties — 새 자리(~/.stata_mcp)에 없으면 옮기고, 있으면 옛것만 지운다 (설정을 잃지 않게)
    *   plus/jar/helpdb_skip — help DB 거절 표시의 옛 자리 (help DB 는 이제 업데이트가 받아 온다)
    *   ~/.stata_mcp/notice_marketplace — 0.14.1 의 마켓플레이스 안내 끄기 (0.14.2 엔 그 안내 없음)
    *   ~/.stata_mcp/skip_update — 베타에서 잠깐 쓴 "되돌린 판까지 알림 끄기" (없앰)
    *   plus/jar/javapath — 옛 Java 프록시(채팅용 mcpb 의 launch.sh)가 Stata 내장 Java 를 찾던 파일. 연결이 더는 안 쓴다
    *     (Mac 채팅용 mcpb 는 javapath 가 없으면 시스템 java 로 폴백한다 — 마켓플레이스 플러그인은 원래 안 씀)
    local oldp `"`c(sysdir_plus)'jar/stata_mcp.properties"'
    capture confirm file `"`oldp'"'
    if !_rc {
        capture confirm file `"`dir'/stata_mcp.properties"'
        if _rc capture copy `"`oldp'"' `"`dir'/stata_mcp.properties"'
        capture confirm file `"`dir'/stata_mcp.properties"'
        if !_rc capture erase `"`oldp'"'
    }
    capture erase `"`c(sysdir_plus)'jar/helpdb_skip"'
    capture erase `"`c(sysdir_plus)'jar/javapath"'
    capture erase `"`dir'/notice_marketplace"'
    capture erase `"`dir'/skip_update"'
    if `ko' di as text "[Stata-MCP] v`ver' 로 바꿨습니다"
    else    di as text "[Stata-MCP] Updated to v`ver'"
end

* ─── 되돌리기 ─────────────────────────────────────────────────────────────
cap program drop _mcp_stage_rollback
program _mcp_stage_rollback, rclass
    local ko = substr("`c(locale_ui)'", 1, 2) == "ko"   // Stata 화면 언어가 한국어면 업데이트 안내를 한글로
    return scalar ok = 0
    mcp_path
    local dir `"`r(dir)'"'
    local pkg `"`r(pkg)'"'
    _mcp_stage_rd `"`pkg'/PREV"'
    local prev `"`r(v)'"'
    local d `"`pkg'/`prev'"'
    capture confirm file `"`d'/READY"'
    if `"`prev'"' == "" | _rc {
        if `ko' di as error "[Setup] 보관된 이전 판이 아직 없습니다 - 다음 업데이트부터 보관됩니다."
        else    di as error "[Setup] No previous version is kept yet - it is kept from the next update on."
        exit
    }
    _mcp_stage_rd `"`pkg'/CURRENT"'
    local cur `"`r(v)'"'
    foreach m in DONE_ADO DONE_JAR DONE_SERVER DONE_HELPDB {
        capture erase `"`d'/`m'"'
    }
    _mcp_stage_wr `"`pkg'/STAGED"' `"`prev'"'
    * 되돌린 뒤에도 새 판은 알린다 (받을지는 사용자가 — 11-30 사용자 결정. 예전의 skip_update 는 없앰)
    return scalar ok = 1
    return local ver `"`prev'"'
end

* ─── stata.trk 의 stata-mcp 기록 중복 정리 ───────────────────────────────
* net install 할 때마다 같은 이름(stata-mcp)의 기록이 쌓여, 여럿이면 ado uninstall stata-mcp 가 이름 모호로
* 실패한다. 맨 마지막(가장 최근 설치) 한 건만 남기고 나머지 stata-mcp 기록을 지운다. 파일은 건드리지 않는다
* (ado uninstall [번호] 는 같은 파일을 실제로 지운다 — 쓰지 않음). 기록 한 건 = "S …" 줄부터 "e" 줄까지.
* 다른 패키지의 기록과 머리말은 한 글자도 바꾸지 않는다. 고치기 전 stata.trk.mcp-bak 으로 백업.
cap program drop _mcp_stage_trkclean
program _mcp_stage_trkclean, rclass
    syntax [, TRK(string)]
    return scalar removed = 0
    if `"`trk'"' == "" local trk `"`c(sysdir_plus)'stata.trk"'
    capture confirm file `"`trk'"'
    if _rc exit
    * 줄 처리는 Mata 로 — 설명 줄에 백틱 · 따옴표가 있어 매크로로 다루면 깨진다 (r(132) 실측)
    tempfile new
    local removed 0
    capture mata: st_local("removed", strofreal(_mcp_stage_trk(st_local("trk"), st_local("new"))))
    if _rc | `removed' == 0 exit
    capture copy `"`trk'"' `"`trk'.mcp-bak"', replace
    if _rc exit
    capture copy `"`new'"' `"`trk'"', replace
    if _rc exit
    return scalar removed = `removed'
end

* stata.trk 를 읽어 stata-mcp 기록 중 마지막 한 건만 남긴 글을 out 에 쓰고, 지운 기록 수를 돌려준다 (0 = 쓸 것 없음)
mata:
real scalar _mcp_stage_trk(string scalar trk, string scalar out)
{
    string colvector L, O, B
    real scalar i, n, tot, seen, inent, ismcp, fh

    L = cat(trk)
    n = rows(L)
    tot = sum(L :== "N stata-mcp.pkg")
    if (tot <= 1) return(0)
    O = J(0, 1, "")
    B = J(0, 1, "")
    inent = 0
    seen = 0
    ismcp = 0
    for (i = 1; i <= n; i++) {
        if (!inent & substr(L[i], 1, 2) == "S ") {
            inent = 1
            B = J(0, 1, "")
            ismcp = 0
        }
        if (inent) {
            B = B \ L[i]
            if (L[i] == "N stata-mcp.pkg") {
                ismcp = 1
                seen++
            }
            if (L[i] == "e") {
                if (!ismcp | seen == tot) O = O \ B
                inent = 0
            }
        }
        else O = O \ L[i]
    }
    if (inent) O = O \ B
    fh = fopen(out, "w")
    for (i = 1; i <= rows(O); i++) fput(fh, O[i])
    fclose(fh)
    return(tot - 1)
}
end

* ─── 기록 비우기 ─────────────────────────────────────────────────────────
cap program drop _mcp_stage_clear
program _mcp_stage_clear, rclass
    syntax [, KEEP(string)]
    mcp_path
    local pkg `"`r(pkg)'"'
    local n 0
    local dl : dir `"`pkg'"' dirs "*"
    foreach x of local dl {
        if `"`x'"' != `"`keep'"' {
            _mcp_stage_rmdir `"`pkg'/`x'"'
            local ++n
        }
    }
    * ROLLBACK_NOTICED — 서버가 되돌린 판 안내를 한 번 했다는 기록 (getStataInfo update)
    foreach k in CURRENT PREV ROLLBACK_NOTICED {
        capture erase `"`pkg'/`k'"'
    }
    if `"`keep'"' == "" capture erase `"`pkg'/STAGED"'
    return scalar n = `n'
end

* ─── 도움 ─────────────────────────────────────────────────────────────────
* 첨부(드론 jar · 서버 실행 파일) 주소 → r(url).
*   https://raw.githubusercontent.com/<owner>/<repo>/... → https://github.com/<owner>/<repo>/releases/download/<판>
*   그 밖(로컬 폴더 등) → base 그대로
cap program drop _mcp_stage_asset
program _mcp_stage_asset, rclass
    syntax , BASE(string) VER(string)
    local url `"`base'"'
    if regexm(`"`base'"', "^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/") {
        local url "https://github.com/`=regexs(1)'/`=regexs(2)'/releases/download/`ver'"
    }
    return local url `"`url'"'
end

* 서버에 붙은 Stata 수 → r(n) (서버가 없거나 응답이 없으면 0). 이 세션에 드론이 없을 때 부르면 = 다른 Stata 수.
cap program drop _mcp_stage_others
program _mcp_stage_others, rclass
    syntax [, BRIDGEPORT(integer 8080)]
    tempfile chk
    local t1 = c(timeout1)
    local t2 = c(timeout2)
    quietly set timeout1 1
    quietly set timeout2 1
    capture copy "http://127.0.0.1:`bridgeport'/api/drones" `"`chk'"', replace
    local rc = _rc
    quietly set timeout1 `t1'
    quietly set timeout2 `t2'
    local n 0
    if !`rc' {
        tempname fh
        capture file open `fh' using `"`chk'"', read text
        if !_rc {
            file read `fh' line
            capture file close `fh'
            if regexm(`"`macval(line)'"', `""count":([0-9]+)"') local n = real(regexs(1))
        }
    }
    return scalar n = `n'
end

* 파일 첫 줄 → r(v) (없으면 "")
cap program drop _mcp_stage_rd
program _mcp_stage_rd, rclass
    args f
    local v ""
    capture confirm file `"`f'"'
    if !_rc {
        tempname fh
        capture file open `fh' using `"`f'"', read text
        if !_rc {
            file read `fh' v
            capture file close `fh'
        }
    }
    return local v = strtrim(`"`v'"')
end

* 파일에 한 줄 (실패는 조용히 — 다음에 다시 한다)
cap program drop _mcp_stage_wr
program _mcp_stage_wr
    args f v
    tempname fh
    capture quietly {
        file open `fh' using `"`f'"', write text replace
        file write `fh' `"`v'"' _n
        file close `fh'
    }
end

* 폴더 안 파일을 지우고 폴더를 지운다 (Stata 는 빈 폴더만 지울 수 있다)
cap program drop _mcp_stage_rmdir
program _mcp_stage_rmdir
    args d
    local fl : dir `"`d'"' files "*"
    foreach f of local fl {
        capture erase `"`d'/`f'"'
    }
    capture rmdir `"`d'"'
end

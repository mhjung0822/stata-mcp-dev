*! mcp_path  v0.1.0  30nov2026
*!
*! Stata-MCP 경로 한 곳 — 받는 주소 · 고정 자리(~/.stata_mcp/bin: 서버 실행 파일 · 드론 jar · help DB) · 받아 둔 판(pkg).
*! 다른 ado 는 경로를 직접 만들지 않고 이 명령의 r() 를 쓴다.
*!
*!   mcp_path
*!     r(base)    받는 주소 (패키징 때 채널에 맞게 바뀐다 — 원본 = 정식)
*!     r(home)    홈 폴더 (cd ~ 로 읽는다 — USERPROFILE 은 Windows Stata 17 에서 한글 사용자 이름이 깨진다)
*!     r(dir)     ~/.stata_mcp
*!     r(bin)     ~/.stata_mcp/bin
*!     r(server)  ~/.stata_mcp/bin/stata-mcp-server(.exe)    r(name) 그 파일 이름
*!     r(jar)     드론 jar — 이 세션이 쓰는 것($MCP_JAR) > 고정 자리 > 옛 자리(PLUS jar/, 0.14.1 까지)
*!     r(pkg)     ~/.stata_mcp/pkg — 받아 둔 판 (mcp_stage)
*!
*! 드론 jar 는 javacall ..., classpath(r(jar)) 로 올린다. 한 세션 안에서는 같은 경로 문자열이어야 같은 드론이다
*! (경로가 다르면 다른 클래스 로더 = 다른 드론). 그래서 연결이 처음 정한 경로를 $MCP_JAR 에 두고 계속 쓴다.

cap program drop mcp_path
program mcp_path, rclass
    version 17.0
    return local base "https://raw.githubusercontent.com/mhjung0822/stata-mcp-dev/main/release"

    local old `"`c(pwd)'"'
    quietly cd ~
    local home `"`c(pwd)'"'
    quietly cd `"`old'"'
    * 홈 뒤로는 / 로 잇는다 (Windows 의 Stata · winexec · javacall classpath 모두 받는다 — 한글 경로 실측 ✓)
    local dir `"`home'/.stata_mcp"'
    local bin `"`dir'/bin"'
    local name = cond("`c(os)'" == "Windows", "stata-mcp-server.exe", "stata-mcp-server")

    local jar `"$MCP_JAR"'
    if `"`jar'"' == "" {
        local jar `"`bin'/stata-drone.jar"'
        capture confirm file `"`jar'"'
        if _rc {
            * 옛 자리는 PLUS jar/ 로 정확히 — findfile 은 작업 폴더(.)의 같은 이름 파일도 집는다
            capture confirm file `"`c(sysdir_plus)'jar/stata-drone.jar"'
            if !_rc local jar `"`c(sysdir_plus)'jar/stata-drone.jar"'
        }
    }

    return local home   `"`home'"'
    return local dir    `"`dir'"'
    return local bin    `"`bin'"'
    return local name   "`name'"
    return local server `"`bin'/`name'"'
    return local jar    `"`jar'"'
    return local pkg    `"`dir'/pkg"'
end

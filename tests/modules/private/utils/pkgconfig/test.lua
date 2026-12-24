import("private.utils.pkgconfig")

function _make_fake_pkgconfig()
    local tmpdir = os.tmpfile() .. ".pkgconfig-detect"
    os.mkdir(tmpdir)
    local program = path.join(tmpdir, "pkg-config")
    io.writefile(program, "#!/bin/sh\nprintf '%s\\n' \"$PKG_CONFIG_PATH\"\n")
    os.vrunv("chmod", {"+x", program})
    return tmpdir, program
end

function test_format_path_for_msys(t)
    t:are_equal(pkgconfig.format_path({"C:\\Users\\foo\\pkgconfig"}, "msys"),
        "/c/Users/foo/pkgconfig")
    t:are_equal(pkgconfig.format_path({"C:\\Users\\foo\\pkgconfig", "D:\\bar\\pkgconfig"}, "msys"),
        "/c/Users/foo/pkgconfig:/d/bar/pkgconfig")
    t:are_equal(pkgconfig.format_path({"/usr/lib/pkgconfig"}, "msys"),
        "/usr/lib/pkgconfig")
    t:are_equal(pkgconfig.format_path({}, "msys"), "")
end

function test_format_path_for_cygwin(t)
    t:are_equal(pkgconfig.format_path({"C:\\Users\\foo\\pkgconfig"}, "cygwin"),
        "/cygdrive/c/Users/foo/pkgconfig")
end

function test_get_tool_from_dep(t)
    local tmpdir = os.tmpfile() .. ".pkgconfig"
    local bindir = path.join(tmpdir, "bin")
    os.mkdir(tmpdir)
    os.mkdir(bindir)
    local program = path.join(bindir, "pkgconf.exe")
    io.writefile(program, "")
    local dep = {
        is_plat = function (_, ...)
            for _, plat in ipairs({...}) do
                if plat == "msys" then
                    return true
                end
            end
        end,
        installdir = function () return bindir end,
        plat = function () return "msys" end
    }
    local package = {
        is_plat = function () return false end,
        dep = function (_, name)
            if name == "pkgconf" then
                return dep
            end
        end
    }
    local tool = pkgconfig.get_tool(package)
    t:are_equal(tool.program, program)
    t:are_equal(tool.plat, "msys")
    os.tryrm(tmpdir)
end

function test_get_program_plat_on_host(t)
    if is_host("windows") then
        return t:skip("windows path detection is covered by MSYS2 CI")
    end
    t:are_equal(pkgconfig.get_program_plat("/usr/bin/pkg-config"), os.host())
end

function test_get_tool_without_dep(t)
    if is_host("windows") then
        return t:skip("requires a shell script as fake pkg-config")
    end
    local tmpdir, program = _make_fake_pkgconfig()
    local oldpath = os.getenv("PATH")
    local detectcache = import("core.cache.detectcache")
    detectcache:clear()
    os.setenv("PATH", tmpdir .. path.envsep() .. oldpath)
    local tool = pkgconfig.get_tool({
        dep = function () end,
        is_plat = function () return false end
    })
    os.setenv("PATH", oldpath)
    detectcache:clear()
    os.tryrm(tmpdir)
    t:require(tool)
    t:are_equal(tool.program, program)
    t:are_equal(tool.plat, os.host())
end

function test_detect_pkgconfig_env(t)
    if is_host("windows") then
        return t:skip("requires a shell script as fake pkg-config")
    end
    local tmpdir = _make_fake_pkgconfig()
    local oldpath = os.getenv("PATH")
    local detectcache = import("core.cache.detectcache")
    detectcache:clear()
    os.setenv("PATH", tmpdir .. path.envsep() .. oldpath)
    local detect_pkgconfig = import("lib.detect.pkgconfig", {anonymous = true})
    local result = detect_pkgconfig.variables("foo", "bar", {configdirs = {"/a", "/b"}})
    os.setenv("PATH", oldpath)
    detectcache:clear()
    os.tryrm(tmpdir)
    t:are_equal(result and result.bar, "/a:/b")
end

import("private.utils.pkgconfig")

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
        "/c/Users/foo/pkgconfig")
end

function test_get_plat_from_dep(t)
    local package = {
        dep = function (_, name)
            if name == "pkgconf" then
                return {plat = function () return "msys" end}
            end
        end
    }
    t:are_equal(pkgconfig.get_plat(package), "msys")
end

function test_get_plat_without_dep(t)
    local package = {
        dep = function () end
    }
    local expected = is_subhost("msys", "cygwin") and os.subhost() or os.host()
    t:are_equal(pkgconfig.get_plat(package), expected)
end

function test_is_windows(t)
    local function package_with_plat(plat)
        local dep = {plat = function () return plat end}
        return {
            dep = function (_, name)
                if name == "pkgconf" then
                    return dep
                end
            end
        }
    end
    t:require(pkgconfig.is_windows(package_with_plat("windows")))
    t:require(pkgconfig.is_windows(package_with_plat("mingw")))
    t:require(pkgconfig.is_windows(package_with_plat("msys")))
    t:require(pkgconfig.is_windows(package_with_plat("cygwin")))
    t:require_not(pkgconfig.is_windows(package_with_plat("linux")))
    t:require_not(pkgconfig.is_windows(package_with_plat("macosx")))
end

function test_get_program_from_dep(t)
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
    t:are_equal(pkgconfig.get_program(package), program)
    os.tryrm(tmpdir)
end

--!A cross-platform build utility based on Lua
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
--
-- Copyright (C) 2015-present, Xmake Open Source Community.
--
-- @author      chooyy
-- @file        pkgconfig.lua
--

-- imports
import("lib.detect.find_tool")

-- get the pkg-config package dependency
function _get_dep(package)
    return package:dep("pkgconf") or package:dep("pkg-config")
end

-- find the pkg-config program in the given package
function _find_program(dep)
    local suffix = dep:is_plat("windows", "mingw", "msys", "cygwin") and ".exe" or ""
    local bindir = dep:installdir("bin")
    for _, name in ipairs({"pkgconf", "pkg-config"}) do
        local program = path.join(bindir, name .. suffix)
        if os.isfile(program) then
            return program
        end
    end
end

-- get the runtime platform of a host tool
function _get_host_tool_plat()
    if is_subhost("msys", "cygwin") then
        return os.subhost()
    end
    return os.host()
end

-- get the runtime platform of pkg-config, host packages use the subhost on msys/cygwin
function get_plat(package)
    local dep = _get_dep(package)
    if dep then
        return dep:plat()
    end
    return _get_host_tool_plat()
end

-- is the pkg-config runtime a windows-family platform?
function is_windows(package)
    local plat = get_plat(package)
    return plat == "windows" or plat == "mingw" or plat == "msys" or plat == "cygwin"
end

-- get the pkg-config program
--
-- we need force to find it, because package install environments will be changed
-- meson needs the full path of pkg-config, otherwise it may find the msys2
-- pkg-config from PATH instead of the package dependency
-- @see https://github.com/xmake-io/xmake/issues/5474
--
-- @return      the full path of pkg-config or nil
--
function get_program(package)
    local dep = _get_dep(package)
    if dep then
        local program = _find_program(dep)
        if program then
            return program
        end
    end
    if package:is_plat("windows") then
        local pkgconf = find_tool("pkgconf", {force = true})
        if pkgconf then
            return pkgconf.program
        end
    end
    local pkgconfig = find_tool("pkg-config", {force = true})
    if pkgconfig then
        return pkgconfig.program
    end
end

-- format PKG_CONFIG_PATH for the pkg-config runtime
--
-- msys2/cygwin pkg-config expects posix paths and ':' separators, even when
-- xmake itself is a native windows process.
-- @see https://github.com/xmake-io/xmake-repo/issues/3442
--
function format_path(paths, plat)
    if not plat then
        plat = _get_host_tool_plat()
    end
    if plat == "msys" or plat == "cygwin" then
        local result = {}
        for _, p in ipairs(paths) do
            table.insert(result, path.cygwin(p))
        end
        return path.joinenv(result, ":")
    end
    return path.joinenv(paths)
end

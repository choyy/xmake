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

-- get the runtime platform of the given pkg-config program
--
-- pkg-config from a dependency package uses the host package platform, but
-- a system pkg-config may still be an msys2/cygwin program on windows.
--
function get_program_plat(program)
    if not program or not is_host("windows") then
        return os.host()
    end
    local dir = path.directory(program)
    if dir then
        if os.isfile(path.join(dir, "cygwin1.dll")) then
            return "cygwin"
        end
        if os.isfile(path.join(dir, "msys-2.0.dll")) or os.isfile(path.join(dir, "msys-1.0.dll")) then
            return "msys"
        end
    end
    local program_unix = program:gsub("\\", "/")
    if program_unix:find("/usr/bin/", 1, true) then
        return "msys"
    end
    if is_subhost("cygwin") and not program_unix:find("/mingw", 1, true) then
        return "cygwin"
    end
    return "windows"
end

-- get the pkg-config tool
--
-- we need force to find it, because package install environments will be changed
-- meson needs the full path of pkg-config, otherwise it may find the msys2
-- pkg-config from PATH instead of the package dependency
-- @see https://github.com/xmake-io/xmake/issues/5474
--
-- @return      {program = ..., plat = ...} or nil
--
function get_tool(package)
    local dep = _get_dep(package)
    if dep then
        local program = _find_program(dep)
        if program then
            return {program = program, plat = dep:plat()}
        end
    end
    local prefer_pkgconf = is_host("windows") or package:is_plat("windows")
    if prefer_pkgconf then
        local pkgconf = find_tool("pkgconf", {force = true})
        if pkgconf then
            return {program = pkgconf.program, plat = get_program_plat(pkgconf.program)}
        end
    end
    local pkgconfig = find_tool("pkg-config", {force = true})
    if pkgconfig then
        return {program = pkgconfig.program, plat = get_program_plat(pkgconfig.program)}
    end
    if not prefer_pkgconf then
        local pkgconf = find_tool("pkgconf", {force = true})
        if pkgconf then
            return {program = pkgconf.program, plat = get_program_plat(pkgconf.program)}
        end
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
        plat = os.host()
    end
    if plat == "msys" then
        local result = {}
        for _, p in ipairs(paths) do
            table.insert(result, path.cygwin(p))
        end
        return path.joinenv(result, ":")
    elseif plat == "cygwin" then
        local result = {}
        for _, p in ipairs(paths) do
            -- cygwin uses /cygdrive/<drive>/... by default
            local p = path.cygwin(p)
            local drive, rest = p:match("^/(%a)(/.*)$")
            if drive then
                p = "/cygdrive/" .. drive .. rest
            end
            table.insert(result, p)
        end
        return path.joinenv(result, ":")
    end
    return path.joinenv(paths)
end

local Efile = require "efile"

local cole =
    "cole-v0.2.4-fast-linux-x86_64"
    -- "cole-v0.2.4-debug-linux-x86_64"
    -- "../Cole/zig-out/bin/cole-debug"

---@class Project.Settings
local settings = {
    name      = "tradelog",
    version   = "0.0.1",

    efile     = Efile,

    cole      = cole.." ",
    coleflags = "--supress-warnings "
                .."-I src "
                .."-I ../Cole/stdlib "
                .."-o tradelog ",

    dependencies = {
        ["microui"] = {
            url = "https://github.com/rxi/microui.git",
            build_action = {
                "gcc -c src/microui.c -o microui.o",
                "ar rcs libmicroui.a microui.o"
            },
            build_dirs = { "src" },
            build_artifacts = { "libmicroui.a" }
        },
        ["raylib"] = {
            build_artifacts = { "raylib" }
        }
    }
}

local function fetch_deps()
    local fetch_step = Efile.Step
        .init("fetch-deps", { always_run = true })
        :dependOnFile("build.lua")

    local steps = {}

    for name, data in pairs(settings.dependencies) do
        local dep_step = "fetch-"..name
        local source_dir = "thirdparty/"..name.."/"

        fetch_step:dependOnStep(dep_step)

        local dep = nil
        local f = io.open(source_dir)
        if f then
            f:close()

            dep = Efile.Step
                .init(dep_step)
                :action("echo '"..name.." is already installed.'")
        elseif data.url then
            dep = Efile.Step
                .init(dep_step, { always_run = true })
                :dependOnFile("build.lua")
                :action("git clone "..data.url.." --depth=1 "..source_dir)

            for _, action in ipairs(data.build_action) do
                dep:action("cd "..source_dir.." && "..action)
            end
        else
            dep = Efile.Step
                .init(dep_step)
        end

        if data.build_dirs then
            table.insert(data.build_dirs, "")
            for _, dir in ipairs(data.build_dirs) do
                if data.url then dir = source_dir..dir end
                settings.coleflags = settings.coleflags
                    .."-I "..dir.." "
                    .."-L "..dir.." "
            end
        end

        for _, art in ipairs(data.build_artifacts) do
            if data.url then art = source_dir..art end
            settings.coleflags = settings.coleflags.."-l "..art.." "
        end

        table.insert(steps, dep)
    end

    table.insert(steps, fetch_step)
    return steps
end

local project = Efile.Project
    .init(settings.name)
    :multiStep(fetch_deps())

project
    :step(Efile.Step
        .init("all")
        :dependOnStep("fetch-deps")
        :action(settings.cole..settings.coleflags.."main.cole"))

    :step(Efile.Step
        .init("clean")
        :action("rm -rf build"))

    :step(Efile.Step
        .init("help")
        :action(function()
            print("Available Steps:")
            for name, _ in pairs(project.steps) do
                print("    "..name)
            end
        end))


print(project:build(arg[1]) or "Success")

local scratch = vim.fn.tempname()
local roadmap = scratch .. "/quant-dev-roadmap"
local development = roadmap .. "/development"
local manifest = development .. "/config/rust/Cargo.toml"

local function fixture(path, content)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  assert(vim.fn.writefile({ content }, path) == 0)
  return path
end

local function equal(expected, actual)
  assert(vim.deep_equal(expected, actual), ("Expected %s, got %s"):format(vim.inspect(expected), vim.inspect(actual)))
end

local ok, err = xpcall(function()
  vim.fn.mkdir(roadmap .. "/.git", "p")
  vim.fn.mkdir(development .. "/.git", "p")
  fixture(manifest, "[package]")
  local exercise = fixture(development .. "/P0/exercise/rust/main_test.rs", "// Exercise test")
  local shared = fixture(development .. "/config/rust/src/lib.rs", "// Shared crate")
  local nested = fixture(development .. "/tool/src/main.rs", "fn main() {}")
  fixture(development .. "/tool/Cargo.toml", "[package]")
  local outside = fixture(roadmap .. "/tools/example.rs", "fn main() {}")
  local conventional = fixture(scratch .. "/project/src/main.rs", "fn main() {}")
  fixture(scratch .. "/project/Cargo.toml", "[package]")

  -- The resolver test does not run or require a language server.
  vim.notify = function() end
  dofile("lua/plugins/rustacean.lua").init()
  local server = vim.g.rustaceanvim.server
  local function fallback(file)
    return vim.fs.dirname(file)
  end

  equal(roadmap, server.root_dir(exercise, fallback))
  equal(roadmap, server.root_dir(shared, fallback))
  for _, file in ipairs({ nested, outside, conventional }) do
    equal(fallback(file), server.root_dir(file, fallback))
  end

  local defaults = { ["rust-analyzer"] = { vfs = { extraIncludes = { scratch .. "/existing" } } } }
  local settings = server.settings(roadmap, defaults)
  local ra = settings["rust-analyzer"]
  equal({ manifest }, ra.linkedProjects)
  equal({ scratch .. "/existing", development }, ra.vfs.extraIncludes)
  equal({ scratch .. "/existing" }, defaults["rust-analyzer"].vfs.extraIncludes)
  equal(settings, server.settings(roadmap, settings))
  equal(defaults, server.settings(scratch .. "/project", defaults))
end, debug.traceback)

vim.fn.delete(scratch, "rf")
assert(ok, err)
print("PASS Rust workspace and VFS")

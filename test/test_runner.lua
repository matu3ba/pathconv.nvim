-- Usage
-- * nvim --headless --clean -l nvim_test_runner.lua
-- * DEBUG=1 nvim --headless --clean -l nvim_test_runner.lua
-- * find . -name "*.lua" | entr -c nvim --headless --clean -l nvim_test_runner.lua

--=imports
--=tests_state
--=functions
--=tests_exec
--=tests_result

-- No convention in neovim how to do debug logs, log redirection etc.
local is_debug = os.getenv 'DEBUG' == '1' or os.getenv 'NVIM_LOG_LEVEL' == 'debug'
-- for every directory listed in 'runtimepath' neovim searches <entry>/lua/?.lua and <entry>/lua/?/init.lua
local cwd0, err0, err_name0 = vim.uv.cwd()
assert(cwd0 and err0 == nil, string.format('%s: %s', err0, err_name0))
vim.opt.rtp:prepend(cwd0)

--=imports
local pc_l0_pure = require 'pathconv.l0_pure'
local pc_l0_proc = require 'pathconv.l0_proc'
local pc_l1_api = require 'pathconv.l1_api'

--=tests_state
local failures = 0

--=functions
local function debug_print(str)
  if is_debug then print(str) end
end

local function assert_eq(expected, actual, desc)
  if expected ~= actual then
    print(string.format("❌ FAIL: '%s | Exp: '%q' | Act: '%q'", desc, expected, actual))
    failures = failures + 1
  else
    debug_print(string.format('✅ PASS: %s', desc))
  end
end

-- local function assert_deep_eq(expected, actual, desc)
--   if not vim.deep_equal(expected, actual) then
--     print(string.format("❌ FAIL: '%s' | Exp: '%s' | Act: '%s'", desc, vim.inspect(expected), vim.inspect(actual)))
--     failures = failures + 1
--   else
--     debug_print(string.format('✅ PASS: %s', desc))
--   end
-- end

local function run_ut_shift(text, start_b, end_b, dir, mode)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { text })
  local win = vim.api.nvim_open_win(buf, true, { relative = 'editor', row = 0, col = 0, width = 40, height = 5, style = 'minimal' })

  vim.api.nvim_win_call(win, function()
    vim.api.nvim_win_set_cursor(win, { 1, start_b - 1 })
    vim.cmd.normal { 'v', bang = true }
    vim.api.nvim_win_set_cursor(win, { 1, end_b - 1 })

    ut.textSelectionShift(dir, mode)
  end)

  local res = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ''
  vim.api.nvim_win_close(win, true)
  vim.api.nvim_buf_delete(buf, { force = true })
  return res
end

local function run_pathconv_l0_pure_tests()
  debug_print 'run_pathconv_l0_pure_tests..'
  -- 1. Empty & nil inputs
  for name, fn in pairs {
    toPathW = pc_l0_pure.toPathW,
    toPathN = pc_l0_pure.toPathN,
    toPathU = pc_l0_pure.toPathU,
    toPathM = pc_l0_pure.toPathM,
  } do
    assert_eq('', fn(''), name .. ': empty string')
    assert_eq('', fn(nil), name .. ': nil input')
  end

  -- 2. M.toPathW (Win32 backslash paths)
  local W = pc_l0_pure.toPathW
  assert_eq([[C:\Users\u\f]], W [[C:\Users\u\f]], 'W: Win backslash')
  assert_eq([[C:\Users\u\f]], W [[C:/Users/u/f]], 'W: Win forward slash')
  assert_eq([[c:\Users\u\f]], W [[c:\Users\u\f]], 'W: lowercase drive kept as-is')
  assert_eq([[C:\]], W [[C:\]], 'W: Win drive root backslash')
  assert_eq([[C:\]], W [[C:/]], 'W: Win drive root forward slash')
  assert_eq([[C:\Users\u\f]], W [[/c/Users/u/f]], 'W: MSYS lowercase drive')
  assert_eq([[C:\Users\u\f]], W [[/C/Users/u/f]], 'W: MSYS uppercase drive')
  assert_eq([[C:\Users\u\f]], W [[/mnt/c/Users/u/f]], 'W: WSL /mnt/c path')
  assert_eq([[D:\]], W [[/mnt/d/]], 'W: WSL /mnt/d/ trailing slash')
  assert_eq([[\\server\share\f]], W [[\\server\share\f]], 'W: UNC backslash')
  assert_eq([[\\server\share\f]], W [[//server/share/f]], 'W: UNC forward slash')
  assert_eq([[\\wsl.localhost\Arch\home\u]], W [[\\wsl.localhost\Arch\home\u]], 'W: WSL UNC path')
  assert_eq([[.\foo\bar]], W [[./foo/bar]], 'W: dot relative path')
  assert_eq([[foo\bar\baz]], W [[foo/bar\baz]], 'W: mixed relative path')
  assert_eq(nil, W [[/home/u/f]], 'W: Unix /home path -> nil')
  assert_eq(nil, W [[/dev/code]], 'W: Unix /dev/code -> nil')
  assert_eq(nil, W [[/de/u/f]], 'W: 2-letter Unix root -> nil')
  assert_eq(nil, W [[/]], 'W: Unix root / -> nil')
  assert_eq(nil, W [[C:foo]], 'W: drive-relative C:foo -> nil')
  assert_eq(nil, W [[DEV:\foo]], 'W: invalid device DEV:\\foo -> nil')

  -- 3. M.toPathN (Win32 forward-slash / mixed paths)
  local N = pc_l0_pure.toPathN
  assert_eq([[C:/Users/u/f]], N [[C:\Users\u\f]], 'N: Win backslash -> forward')
  assert_eq([[C:/Users/u/f]], N [[C:/Users/u/f]], 'N: Win forward -> forward')
  assert_eq([[C:/Users/u/f]], N [[/c/Users/u/f]], 'N: MSYS -> Win forward')
  assert_eq([[C:/Users/u/f]], N [[/mnt/c/Users/u/f]], 'N: WSL /mnt/c -> Win forward')
  assert_eq([[//server/share/f]], N [[\\server\share\f]], 'N: UNC backslash -> forward')
  assert_eq([[//server/share/f]], N [[//server/share/f]], 'N: UNC forward -> forward')
  assert_eq([[./foo/bar]], N [[.\foo\bar]], 'N: relative backslash -> forward')
  assert_eq(nil, N [[/home/u/f]], 'N: Unix /home -> nil')
  assert_eq(nil, N [[/dev/code]], 'N: Unix /dev/code -> nil')
  assert_eq(nil, N [[C:foo]], 'N: drive-relative C:foo -> nil')

  -- 4. M.toPathU (WSL / Unix paths)
  local U = pc_l0_pure.toPathU
  assert_eq([[/mnt/c/Users/u/f]], U [[C:\Users\u\f]], 'U: Win backslash -> /mnt/c')
  assert_eq([[/mnt/c/Users/u/f]], U [[C:/Users/u/f]], 'U: Win forward -> /mnt/c')
  assert_eq([[/mnt/c]], U [[C:\]], 'U: Win root C:\\ -> /mnt/c')
  assert_eq([[/mnt/c]], U [[C:/]], 'U: Win root C:/ -> /mnt/c')
  assert_eq([[/mnt/c]], U [[C:]], 'U: bare C: -> /mnt/c')
  assert_eq([[/mnt/c/Users/u/f]], U [[/c/Users/u/f]], 'U: MSYS /c -> /mnt/c')
  assert_eq([[/mnt/c]], U [[/c]], 'U: bare MSYS /c -> /mnt/c')
  assert_eq([[/mnt/c]], U [[/c/]], 'U: trailing MSYS /c/ -> /mnt/c')
  assert_eq([[/mnt/c/Users/u/f]], U [[/mnt/c/Users/u/f]], 'U: already /mnt/c')
  assert_eq([[/home/u/f]], U [[/home/u/f]], 'U: Unix /home preserved')
  assert_eq([[/dev/code]], U [[/dev/code]], 'U: Unix /dev/code preserved')
  assert_eq([[/]], U [[/]], 'U: Unix root / preserved')
  assert_eq([[foo/bar]], U [[foo\bar]], 'U: relative backslash -> forward')
  assert_eq([[./foo/bar]], U [[.\foo\bar]], 'U: dot relative -> forward')
  assert_eq(nil, U [[\\server\share]], 'U: UNC backslash -> nil')
  assert_eq(nil, U [[//server/share]], 'U: UNC forward -> nil')
  assert_eq(nil, U [[\\wsl.localhost\Arch]], 'U: WSL UNC -> nil')
  assert_eq(nil, U [[C:dir]], 'U: drive-relative C:dir -> nil')
  assert_eq(nil, U [[DEV:\foo]], 'U: invalid device DEV:\\foo -> nil')
  assert_eq(nil, U [[NUL:]], 'U: DOS device NUL: -> nil')

  -- 5. M.toPathM (MSYS2 / Git Bash paths)
  local M = pc_l0_pure.toPathM
  assert_eq([[/c/Users/u/f]], M [[C:\Users\u\f]], 'M: Win backslash -> /c')
  assert_eq([[/c/Users/u/f]], M [[C:/Users/u/f]], 'M: Win forward -> /c')
  assert_eq([[/c/]], M [[C:\]], 'M: Win root C:\\ -> /c/')
  assert_eq([[/c/Users/u/f]], M [[/c/Users/u/f]], 'M: already /c')
  assert_eq([[/c/Users/u/f]], M [[/mnt/c/Users/u/f]], 'M: WSL /mnt/c -> /c')
  assert_eq([[/mnt/wsl/ubuntu]], M [[/mnt/wsl/ubuntu]], 'M: non-drive /mnt/wsl preserved')
  assert_eq([[/home/u/f]], M [[/home/u/f]], 'M: Unix /home preserved')
  assert_eq([[//server/share/f]], M [[\\server\share\f]], 'M: UNC backslash -> //')
  assert_eq([[//server/share/f]], M [[//server/share/f]], 'M: UNC forward -> //')
  assert_eq([[foo/bar]], M [[foo\bar]], 'M: relative backslash -> forward')
  assert_eq(nil, M [[C:foo]], 'M: drive-relative C:foo -> nil')
  assert_eq(nil, M [[DEV:]], 'M: invalid device DEV: -> nil')
  assert_eq(nil, M [[DEV:\foo]], 'M: invalid device DEV:\\foo -> nil')

  debug_print 'run_pathconv_l0_pure_tests done'
end

local function run_pathconv_l0_proc_tests()
  debug_print 'run_pathconv_l0_proc_tests..'
  local P = pc_l0_proc

  local deep_seg = string.rep('11223344556677889900/', 15) .. 'file.txt' -- > 320 chars
  local deep_win_fwd = 'C:/' .. deep_seg
  local deep_win_back = 'C:\\' .. deep_seg:gsub('/', '\\')

  -- ==========================================================================
  -- 1. P.cygpath tests
  -- ==========================================================================
  assert_eq(nil, P.cygpath('-u', ''), 'L0 proc (cygpath): empty path -> nil')
  assert_eq(nil, P.cygpath('-u', nil), 'L0 proc (cygpath): nil path -> nil')

  P._has_cygpath = nil
  if vim.fn.executable 'cygpath' == 1 then
    assert_eq('/c/Users/u/f', P.cygpath('-u', [[C:\Users\u\f]]), 'L0 proc (cygpath): -u Win backslash -> /c')
    assert_eq('/c/Users/u/f', P.cygpath('-u', [[C:/Users/u/f]]), 'L0 proc (cygpath): -u Win forward -> /c')
    assert_eq('/c', P.cygpath('-u', [[C:\]]), 'L0 proc (cygpath): -u C:\\ -> /c')
    assert_eq([[C:\Users\u\f]], P.cygpath('-w', '/c/Users/u/f'), 'L0 proc (cygpath): -w /c -> Win backslash')
    assert_eq([[C:/Users/u/f]], P.cygpath('-m', '/c/Users/u/f'), 'L0 proc (cygpath): -m /c -> Win forward')
    assert_eq([[C:\Users\u\f]], P.cygpath('-w', [[C:/Users/u/f]]), 'L0 proc (cygpath): -w Win forward -> backslash')
    assert_eq([[C:/Users/u/f]], P.cygpath('-m', [[C:\Users\u\f]]), 'L0 proc (cygpath): -m Win backslash -> forward')
    assert_eq([[\\server\share\f]], P.cygpath('-w', [[//server/share/f]]), 'L0 proc (cygpath): -w UNC forward -> backslash')
    assert_eq('//server/share/f', P.cygpath('-u', [[\\server\share\f]]), 'L0 proc (cygpath): -u UNC -> //server/share/f')
    assert_eq([[foo\bar\baz.lua]], P.cygpath('-w', [[foo/bar/baz.lua]]), 'L0 proc (cygpath): -w relative forward -> backslash')
    assert_eq([[foo/bar/baz.lua]], P.cygpath('-m', [[foo\bar\baz.lua]]), 'L0 proc (cygpath): -m relative backslash -> forward')
    assert_eq([[C:\a b\a'b\a(b)\äb\💋\f]], P.cygpath('-w', [[C:/a b/a'b/a(b)/äb/💋/f]]), 'L0 proc (cygpath): -w special chars & emoji')
    assert_eq('/c/' .. deep_seg, P.cygpath('-u', deep_win_back), 'L0 proc (cygpath): -u path > MAX_PATH')
    assert_eq(nil, P.cygpath('--invalid-flag', [[C:\Users]]), 'L0 proc (cygpath): invalid flag -> nil')
    assert_eq(nil, P.cygpath('-u', '-leading-hyphen-looks-like-flag'), 'L0 proc (cygpath): leading hyphen -> nil')
  else
    assert_eq(nil, P.cygpath('-u', [[C:\Users]]), 'L0 proc (cygpath): unavailable -> nil')
    assert_eq(false, P._has_cygpath, 'L0 proc (cygpath): negative caches false')
  end

  -- ==========================================================================
  -- 2. P.wslpath tests
  -- ==========================================================================
  assert_eq(nil, P.wslpath('-u', ''), 'L0 proc (wslpath): empty path -> nil')
  assert_eq(nil, P.wslpath('-u', nil), 'L0 proc (wslpath): nil path -> nil')

  P._wsl_bin = nil
  local has_wsl = (vim.fn.has 'wsl' == 1 and vim.fn.executable 'wslpath' == 1)
    or (vim.fn.has 'wsl' == 0 and vim.fn.executable 'wsl.exe' == 1)

  if has_wsl then
    -- -u expects Windows paths -> Linux /mnt/<drive>
    assert_eq('/mnt/c/Users/u/f', P.wslpath('-u', [[C:\Users\u\f]]), 'L0 proc (wslpath): -u Win backslash -> /mnt/c')
    assert_eq('/mnt/c/Users/u/f', P.wslpath('-u', [[C:/Users/u/f]]), 'L0 proc (wslpath): -u Win forward -> /mnt/c')
    assert_eq('/mnt/c', P.wslpath('-u', [[C:\]]), 'L0 proc (wslpath): -u C:\\ -> /mnt/c (trailing slash trimmed)')
    assert_eq('/mnt/c', P.wslpath('-u', [[C:/]]), 'L0 proc (wslpath): -u C:/ -> /mnt/c')
    assert_eq([[/mnt/c/a b/a'b/a(b)/äb/💋/f]], P.wslpath('-u', [[C:\a b\a'b\a(b)\äb\💋\f]]), 'L0 proc (wslpath): -u special chars & emoji')
    assert_eq('/mnt/c/' .. deep_seg, P.wslpath('-u', deep_win_back), 'L0 proc (wslpath): -u path > MAX_PATH')

    -- -w / -m expect Linux paths -> Windows paths
    assert_eq([[C:\Users\u\f]], P.wslpath('-w', '/mnt/c/Users/u/f'), 'L0 proc (wslpath): -w /mnt/c -> Win backslash')
    assert_eq([[C:/Users/u/f]], P.wslpath('-m', '/mnt/c/Users/u/f'), 'L0 proc (wslpath): -m /mnt/c -> Win forward')
    assert_eq([[C:\]], P.wslpath('-w', '/mnt/c'), 'L0 proc (wslpath): -w /mnt/c -> C:\\')
    assert_eq([[C:/]], P.wslpath('-m', '/mnt/c'), 'L0 proc (wslpath): -m /mnt/c -> C:/')
    assert_eq([[foo\bar\baz.lua]], P.wslpath('-w', 'foo/bar/baz.lua'), 'L0 proc (wslpath): -w relative forward -> backslash')
    assert_eq('foo/bar/baz.lua', P.wslpath('-m', 'foo/bar/baz.lua'), 'L0 proc (wslpath): -m relative forward -> forward')
    assert_eq([[C:\a b\a'b\a(b)\äb\💋\f]], P.wslpath('-w', [[/mnt/c/a b/a'b/a(b)/äb/💋/f]]), 'L0 proc (wslpath): -w special chars & emoji')
    assert_eq(deep_win_back, P.wslpath('-w', '/mnt/c/' .. deep_seg), 'L0 proc (wslpath): -w path > MAX_PATH')
    assert_eq(deep_win_fwd, P.wslpath('-m', '/mnt/c/' .. deep_seg), 'L0 proc (wslpath): -m path > MAX_PATH')

    -- WSL distro UNC roundtrip (\\wsl.localhost\<Distro>\home <-> /home)
    local wsl_unc_home = P.wslpath('-w', '/home')
    if wsl_unc_home then
      assert_eq('/home', P.wslpath('-u', wsl_unc_home), 'L0 proc (wslpath): -u WSL UNC /home roundtrip')
      assert_eq(wsl_unc_home:gsub('\\', '/'), P.wslpath('-m', '/home'), 'L0 proc (wslpath): -m /home -> WSL UNC forward')
    end

    -- Error & edge-case resilience
    assert_eq(nil, P.wslpath('--invalid-flag', [[C:\Users]]), 'L0 proc (wslpath): invalid flag -> nil')
    assert_eq(nil, P.wslpath('-u', '-leading-hyphen-looks-like-flag'), 'L0 proc (wslpath): leading hyphen -> nil')
  else
    assert_eq(nil, P.wslpath('-u', [[C:\Users]]), 'L0 proc (wslpath): unavailable -> nil')
    assert_eq(false, P._wsl_bin, 'L0 proc (wslpath): negative caches false')
  end

  debug_print 'run_pathconv_l0_proc_tests done'
end

local function run_pathconv_l1_api_tests()
  debug_print 'run_pathconv_l1_api_tests..'
  local A = pc_l1_api
  local P = pc_l0_proc

  local is_win32 = vim.fn.has 'win32' == 1
  local is_win32unix = vim.fn.has 'win32unix' == 1
  local is_wsl = vim.fn.has 'wsl' == 1

  -- 1. Pure l0 paths: proc caches must stay nil (proves no subprocess was spawned)
  P._has_cygpath = nil
  P._wsl_bin = nil

  assert_eq('', A.toPathW(''), 'L1 API: empty -> empty')
  assert_eq('', A.toPathU(nil), 'L1 API: nil -> empty')
  assert_eq([[C:\Users\u]], A.toPathW('/mnt/c/Users/u'), 'L1 API: W uses l0_pure')
  assert_eq('C:/Users/u', A.toPathN('/mnt/c/Users/u'), 'L1 API: N uses l0_pure')
  assert_eq('/mnt/c/Users/u', A.toPathU([[C:\Users\u]]), 'L1 API: U uses l0_pure')
  assert_eq('/c/Users/u', A.toPathM([[C:\Users\u]]), 'L1 API: M uses l0_pure')
  assert_eq([[\\server\share\f]], A.toPathW('//server/share/f'), 'L1 API: W UNC uses l0_pure')
  assert_eq('//server/share/f', A.toPathN([[\\server\share\f]]), 'L1 API: N UNC uses l0_pure')

  assert_eq(nil, P._has_cygpath, 'L1 API: _has_cygpath stayed nil on l0_pure paths')
  assert_eq(nil, P._wsl_bin, 'L1 API: _wsl_bin stayed nil on l0_pure paths')

  -- 2. Uncovered paths with l0_proc disabled: must return nil cleanly
  P._has_cygpath = false
  P._wsl_bin = false

  assert_eq(nil, A.toPathW('/home/u/f'), 'L1 API: W -> nil when l0_proc disabled')
  assert_eq(nil, A.toPathN('/home/u/f'), 'L1 API: N -> nil when l0_proc disabled')
  assert_eq(nil, A.toPathU([[\\server\share\f]]), 'L1 API: U UNC -> nil when l0_proc disabled')

  -- 3. Per-environment live l0_proc fallback integration
  P._has_cygpath = nil
  P._wsl_bin = nil

  if is_win32unix then
    -- MSYS2 / Cygwin: cygpath resolves virtual mounts (e.g. /usr -> C:\msys64\usr)
    local w_usr = A.toPathW('/usr')
    if w_usr then
      assert_eq(true, P._has_cygpath, 'L1 API (win32unix): _has_cygpath populated')
      assert_eq(nil, P._wsl_bin, 'L1 API (win32unix): _wsl_bin untouched')
      assert_eq(w_usr:gsub('\\', '/'), A.toPathN('/usr'), 'L1 API (win32unix): N flips W slashes')
      assert_eq('//server/share/f', A.toPathU([[\\server\share\f]]), 'L1 API (win32unix): U resolves UNC via cygpath')
    end
  elseif is_win32 or is_wsl then
    -- Native Windows or WSL: wslpath resolves /home <-> \\wsl.localhost\<Distro>\home
    local w_home = A.toPathW('/home')
    if w_home then
      assert_eq(true, w_home:match('^\\\\') ~= nil, 'L1 API (win32/wsl): W resolves /home to UNC')
      assert_eq(true, P._wsl_bin ~= nil and P._wsl_bin ~= false, 'L1 API (win32/wsl): _wsl_bin populated')
      assert_eq(nil, P._has_cygpath, 'L1 API (win32/wsl): _has_cygpath untouched')

      local n_home = A.toPathN('/home')
      assert_eq(w_home:gsub('\\', '/'), n_home, 'L1 API (win32/wsl): N flips W slashes')
      assert_eq('/home', A.toPathU(w_home), 'L1 API (win32/wsl): U roundtrips \\\\wsl.localhost\\...')
      assert_eq('/home', A.toPathU(n_home), 'L1 API (win32/wsl): U normalizes //wsl.localhost/... before wslpath')
    end
  end

  -- Reset cache state after tests
  P._has_cygpath = nil
  P._wsl_bin = nil

  debug_print 'run_pathconv_l1_api_tests done'
end

local function run_pathconv_supportstatus_tests()
  debug_print 'run_pathconv_supportstatus_tests..'
  local A = pc_l1_api

  -- 1. Unsupported paths -> must return false
  local unsupported = {
    -- Drive-relative & non-drive device prefixes
    { 'C:foo', 'drive-relative C:foo' },
    { [[C:foo\bar.txt]], 'drive-relative C:foo\\bar.txt' },
    { 'DEV:foo', 'device prefix DEV:foo' },

    -- Root Local Device (\\?\...)
    { [[\\?\C:\Users\u\f]], 'root local device \\\\?\\C:\\...' },
    { [[\\?\C:\]], 'root local device drive root \\\\?\\C:\\' },
    { [[//?/C:/Users/u/f]], 'root local device (fwd) //?/C:/...' },

    -- Extended-length UNC (\\?\UNC\...)
    { [[\\?\UNC\server\share\f]], 'extended UNC \\\\?\\UNC\\...' },
    { [[\\?\UNC\wsl.localhost\Ubuntu\home]], 'extended WSL UNC \\\\?\\UNC\\wsl.localhost\\...' },
    { [[//?/UNC/server/share/f]], 'extended UNC (fwd) //?/UNC/...' },

    -- Win32 Local Device (\\.\...)
    { [[\\.\PhysicalDrive0]], 'physical drive \\\\.\\PhysicalDrive0' },
    { [[\\.\pipe\mypipe]], 'named pipe \\\\.\\pipe\\...' },
    { [[\\.\COM1]], 'COM port \\\\.\\COM1' },
    { [[//./pipe/mypipe]], 'named pipe (fwd) //./pipe/...' },

    -- NT Object Manager (\??\...)
    { [[\??\C:\Users\u\f]], 'NT object path \\??\\C:\\...' },
    { [[\??\UNC\server\share\f]], 'NT object UNC \\??\\UNC\\...' },
    { [[/??/C:/Users/u/f]], 'NT object path (fwd) /??/C:/...' },
  }

  for _, c in ipairs(unsupported) do
    local path, label = c[1], c[2]
    assert_eq(false, A.isSupported(path), 'isSupported -> false: ' .. label)
  end

  -- 2. Supported paths -> must return true (no false positives)
  local supported = {
    { nil, 'nil' },
    { '', 'empty string' },
    { [[C:\Users\u\f]], 'Win32 drive path' },
    { 'C:/Users/u/f', 'Win32 forward-slash path' },
    { 'C:', 'bare drive letter C:' },
    { '/mnt/c/Users/u/f', 'WSL /mnt drive path' },
    { '/c/Users/u/f', 'MSYS2 drive path' },
    { '/home/u/f', 'Unix root path' },
    { [[\\server\share\f]], 'UNC backslash path' },
    { '//server/share/f', 'UNC forward-slash path' },
    { [[\\wsl.localhost\Ubuntu\home]], 'WSL UNC path' },
    { [[foo\bar\baz.lua]], 'relative backslash path' },
    { 'foo/bar/baz.lua', 'relative forward-slash path' },
    { '/dir/file:with:colon', 'Unix path with colon in filename' },
  }

  for _, c in ipairs(supported) do
    local path, label = c[1], c[2]
    assert_eq(true, A.isSupported(path), 'isSupported -> true: ' .. label)
  end

  debug_print 'run_pathconv_supportstatus_tests done'
end

-- local function run_pathconv_unsupported_tests()
--   debug_print 'run_pathconv_unsupported_tests..'
--   local A = pc_l1_api
--   local P = pc_l0_proc
--
--   -- Disable external processes so all assertions are deterministic & environment-independent
--   P._has_cygpath = false
--   P._wsl_bin = false
--
--   -- Format: { input, label, exp_M, exp_W, exp_N, exp_U }
--   local cases = {
--     -- 1. Drive-relative & device prefixes -> cleanly rejected (nil) everywhere
--     { 'C:foo', 'drive-relative C:foo', nil, nil, nil, nil },
--     { [[C:foo\bar.txt]], 'drive-relative C:foo\\bar.txt', nil, nil, nil, nil },
--     { 'DEV:foo', 'device prefix DEV:foo', nil, nil, nil, nil },
--
--     -- 2. Root Local Device (\\?\...) -> only slashes flipped in M/W/N; U returns nil
--     { [[\\?\C:\Users\u\f]], 'root local device', '//?/C:/Users/u/f', [[\\?\C:\Users\u\f]], '//?/C:/Users/u/f', nil },
--     { [[\\?\C:\]], 'root local device drive root', '//?/C:/', [[\\?\C:\]], '//?/C:/', nil },
--
--     -- 3. Extended-length UNC (\\?\UNC\...) -> only slashes flipped in M/W/N; U returns nil
--     { [[\\?\UNC\server\share\f]], 'extended UNC', '//?/UNC/server/share/f', [[\\?\UNC\server\share\f]], '//?/UNC/server/share/f', nil },
--
--     -- 4. Win32 Local Device (\\.\...) -> only slashes flipped in M/W/N; U returns nil
--     { [[\\.\PhysicalDrive0]], 'physical drive', '//./PhysicalDrive0', [[\\.\PhysicalDrive0]], '//./PhysicalDrive0', nil },
--     { [[\\.\pipe\mypipe]], 'named pipe', '//./pipe/mypipe', [[\\.\pipe\mypipe]], '//./pipe/mypipe', nil },
--     { [[\\.\COM1]], 'COM port', '//./COM1', [[\\.\COM1]], '//./COM1', nil },
--
--     -- 5. NT Object Manager (\??\...) -> only slashes flipped across all four
--     { [[\??\C:\Users\u\f]], 'NT object path', '/??/C:/Users/u/f', [[\??\C:\Users\u\f]], '/??/C:/Users/u/f', '/??/C:/Users/u/f' },
--     { [[/??/C:/Users/u/f]], 'NT object path (fwd)', '/??/C:/Users/u/f', nil, nil, '/??/C:/Users/u/f' },
--   }
--
--   for _, c in ipairs(cases) do
--     local path, label, exp_m, exp_w, exp_n, exp_u = c[1], c[2], c[3], c[4], c[5], c[6]
--     assert_eq(exp_m, A.toPathM(path), 'Unsupported (M): ' .. label)
--     assert_eq(exp_w, A.toPathW(path), 'Unsupported (W): ' .. label)
--     assert_eq(exp_n, A.toPathN(path), 'Unsupported (N): ' .. label)
--     assert_eq(exp_u, A.toPathU(path), 'Unsupported (U): ' .. label)
--   end
--
--   P._has_cygpath = nil
--   P._wsl_bin = nil
--
--   debug_print 'run_pathconv_unsupported_tests done'
-- end

local function run_pathconv_tests()
  debug_print 'run_pathconv_tests..'
  run_pathconv_l0_pure_tests()
  run_pathconv_l0_proc_tests()
  run_pathconv_l1_api_tests()
  run_pathconv_supportstatus_tests()
  -- run_pathconv_unsupported_tests()
  debug_print 'run_pathconv_tests done'
end

--=tests_exec
run_pathconv_tests()

--=tests_result
if failures > 0 then
  vim.cmd.cquit()
else
  debug_print 'Result: OK.'
  os.exit(0)
end

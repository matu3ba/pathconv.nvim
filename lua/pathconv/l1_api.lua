---Supported are
---* MSYS2/cygwin paths
---* WSL/Unix paths
---* Windows basic UNC paths, both for windows and UNC-mounted in WSL
---* Windows and Unix relative paths (except for unsupported ones)
---* Windows dos/drive paths (via heuristics)
---Unsupported are
---* Windows Drive-relative paths (C:foo)
---* Windows Root Local Device paths (\\?\...)
---* Windows extended-length paths (\\?\UNC\...)
---* Windows Win32 Local Device paths: named pipes, physical drives (\\.\PhysicalDrive0, COM ports)
---* Windows NT Object Manager/NTDLL paths (\??\...)
---
---Glorious Windows path handling details
---https://projectzero.google/2016/02/the-definitive-guide-on-win32-to-nt.html
---https://fekir.info/post/windows-paths-what-a-mess/#_windows-does-not-support-paths-with-did-i-really-test-them

---layer 1: API to combine pure and extern process dependencies.
local l0_pure = require 'pathconv.l0_pure'
local l0_proc = require 'pathconv.l0_proc'

local M = {}

local is_win32 = vim.fn.has 'win32' == 1
local is_win32unix = vim.fn.has 'win32unix' == 1
local is_wsl = vim.fn.has 'wsl' == 1

---@param p string? Arbitrary Path
---@return boolean Support status
M.isSupported = function(p)
  if not p or p == '' then return true end
  -- \\?\..., \\.\..., \??\... (and forward-slash equivalents //?/..., //./..., /??/...)
  if p:match '^[/\\][/\\][?.][/\\]' or p:match '^[/\\]%?%?[/\\]' then
    return false
  end
  -- Drive-relative (C:foo) or device prefixes (DEV:), allowing only C:\, C:/, or bare C:
  if p:match '^[^/\\]+:' and not p:match '^[A-Za-z]:[/\\]' and not p:match '^[A-Za-z]:$' then
    return false
  end
  return true
end

---@param p string? Arbitrary Path
---@return string? MSYS2/cygwin path xor unsupported (nil)
M.toPathM = function(p)
  local res = l0_pure.toPathM(p)
  if res then return res end
  if is_win32unix then
    return l0_proc.cygpath('-u', p)
  end
  return nil
end

---@param p string? Arbitrary Path
---@return string? MSYS2/cygwin path xor unsupported (nil)
M.toPathN = function(p)
  local w = M.toPathW(p)
  return w and (w:gsub('\\', '/')) or nil
end

---@param p string? Arbitrary Path
---@return string? WSL/Unix path xor unsupported (nil)
M.toPathU = function(p)
  local res = l0_pure.toPathU(p)
  if res then return res end
  if is_win32 or is_wsl then
    local target = p and p:match '^//' and p:gsub('/', '\\') or p
    return l0_proc.wslpath('-u', target)
  elseif is_win32unix then
    return l0_proc.cygpath('-u', p)
  end
  return nil
end

---@param p string? Arbitrary Path
---@return string? Windows path (\\dns_or_ip\... for UNC and C:\... for dos) xor unsupported (nil)
M.toPathW = function(p)
  local res = l0_pure.toPathW(p)
  if res then return res end
  if is_win32unix then
    return l0_proc.cygpath('-w', p)
  elseif is_win32 or is_wsl then
    return l0_proc.wslpath('-w', p)
  end
  return nil
end

return M

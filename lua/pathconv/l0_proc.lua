---layer 0: Process usage of wlspath and cygpath for path conversion.
local M = {}

---@param cmd string[]
---@return string?
local function exec(cmd)
  local r = vim.system(cmd, { text = true }):wait()
  if r.code ~= 0 or not r.stdout or r.stdout == '' then
    return nil
  end
  return (r.stdout:gsub('[\r\n]+$', ''))
end

---@type boolean?
M._has_cygpath = nil

---@param flag '-u'|'-w'|'-m'
---@param p string?
---@return string?
M.cygpath = function(flag, p)
  if not p or p == '' then return nil end
  if M._has_cygpath == nil then
    M._has_cygpath = vim.fn.executable 'cygpath' == 1
  end
  if not M._has_cygpath then return nil end
  return exec { 'cygpath', flag, p }
end

---@type ['wslpath']|['wsl.exe', '--exec', 'wslpath']|false|nil
M._wsl_bin = nil

---@param flag '-u'|'-w'|'-m'
---@param p string?
---@return string?
M.wslpath = function(flag, p)
  if not p or p == '' then return nil end
  if M._wsl_bin == nil then
    if vim.fn.has 'wsl' == 1 then
      M._wsl_bin = vim.fn.executable 'wslpath' == 1 and { 'wslpath' } or false
    else
      M._wsl_bin = vim.fn.executable 'wsl.exe' == 1 and { 'wsl.exe', '--exec', 'wslpath' } or false
    end
  end
  if not M._wsl_bin then return nil end

  local cmd = { unpack(M._wsl_bin) }
  cmd[#cmd + 1] = flag
  cmd[#cmd + 1] = p

  local out = exec(cmd)
  if out and flag == '-u' and #out > 1 then
    out = out:gsub('/+$', '')
  end
  return out
end

return M

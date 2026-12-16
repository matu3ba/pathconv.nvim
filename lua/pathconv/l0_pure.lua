---layer 0: Pure path conversion functions.
local M = {}

---Convert any path to MSYS2 / Git Bash format (`/c/Users/u/f`).
---Standalone (never calls wslpath; works on pure Windows + Git Bash).
---
---Example:
---
---```lua
---M.toPathM([[/c/Users/u/f]])         --> "/c/Users/u/f"
---M.toPathM([[/mnt/c/Users/u/f]])     --> "/c/Users/u/f"
---M.toPathM([[C:/Users/u/f]])         --> "/c/Users/u/f"
---M.toPathM([[C:\Users\u\f]])         --> "/c/Users/u/f"
---M.toPathM([[/home/u/f]])            --> "/home/u/f"
---M.toPathM([[\\server\share\f]])     --> "//server/share/f"
---M.toPathM([[DEV:]])                 --> nil
---```
---
---@param p string? Arbitrary Path
---@return string? MSYS2/cygwin path xor unsupported (nil)
M.toPathM = function(p)
  if not p or p == '' then return '' end
  -- Convert backslashes to forward slashes and strip /mnt/<drive> prefix.
  local u = p:gsub('\\', '/'):gsub('^/mnt/([a-zA-Z])/', '/%1/')
  -- Convert valid drive paths (C:/foo -> /c/foo), rejecting drive-relative (C:foo) or
  -- invalid devices (DEV:/).
  u = u:gsub('^([a-zA-Z]):/', function(d) return '/' .. d:lower() .. '/' end)
  if u:match('^[^/]+:') then return nil end
  return u
end

---Convert drive-backed or UNC paths to Win32 forward-slash format (`C:/Users/u/f`),
---so same as M.toPathW, with / separators.
---Returns `nil` when OS mount resolution (`wslpath`) is required (e.g.
---WSL-internal paths like `/home/u/f`).
---
---Example:
---
---```lua
---M.toPathN([[/c/Users/u/f]])         --> "C:/Users/u/f"
---M.toPathN([[/mnt/c/Users/u/f]])     --> "C:/Users/u/f"
---M.toPathN([[C:/Users/u/f]])         --> "C:/Users/u/f"
---M.toPathN([[C:\Users\u\f]])         --> "C:/Users/u/f"
---M.toPathN([[\\server\share]])       --> "//server/share"
---M.toPathN([[/home/u/f]])            --> nil
---```
---
---@param p string? Arbitrary Path
---@return string? MSYS2/cygwin path xor unsupported (nil)
M.toPathN = function(p)
  local w = M.toPathW(p)
  return w and (w:gsub('\\', '/')) or nil
end

---Convert drive-backed or Unix paths to WSL/Unix format (`/mnt/c/Users/u/f`).
---Returns `nil` when external resolution (`wslpath -u`) is required
---(e.g. UNC paths like `\\server\share` or `\\wsl.localhost\Distro\...`).
---
---Example:
---
---```lua
---toPathU([[/c/Users/u/f]])            --> "/mnt/c/Users/u/f"
---toPathU([[/mnt/c/Users/u/f]])        --> "/mnt/c/Users/u/f"
---toPathU([[C:/Users/u/f]])            --> "/mnt/c/Users/u/f"
---toPathU([[C:\Users\u\f]])            --> "/mnt/c/Users/u/f"
---toPathU([[/home/u/f]])               --> "/home/u/f"
---toPathU([[\\wsl.localhost\Arch]])    --> nil
---```
---
---@param p string? Arbitrary Path
---@return string? WSL/Unix path xor unsupported (nil)
M.toPathU = function(p)
  if not p or p == '' then return '' end
  -- 0. UNC paths (\\server\share or //server/share) -> require wslpath -u
  if p:match('^[/\\][/\\]') then
    return nil
  end

  -- 1. Windows dos/drive paths (C:\foo, C:/foo, or bare C:)
  local drive, rest = p:match('^([a-zA-Z]):[\\/](.*)')
  if not drive then
    drive = p:match('^([a-zA-Z]):$')
    rest = ''
  end

  -- 2. Drive-relative path (C:dir without slash) or invalid paths -> require wslpath -u
  if not drive and p:match('^[^/\\]+:') then
    return nil
  end

  -- 3. MSYS2/Git and WSL drive paths (/c/foo or bare /c)
  if not drive then
    drive, rest = p:match('^/([a-zA-Z])/(.*)')
  end
  if not drive then
    drive = p:match('^/([a-zA-Z])$')
    rest = ''
  end
  -- return path
  if drive then
    local base = '/mnt/' .. drive:lower()
    return (not rest or rest == '') and base or (base .. '/' .. rest:gsub('\\', '/'))
  end

  -- 4. Already a Unix/WSL path (/mnt/c/..., /home/u/f, or bare /)
  if p:match('^/') then
    return p
  end

  -- 5. Pure relative path (foo\bar -> foo/bar)
  return (p:gsub('\\', '/'))
end

---Convert drive-backed, MSYS, `/mnt/<drive>`, or UNC paths to Win32 backslash format (`C:\Users\u\f`).
---Based on reasonable ^[/\][/\] and ^(/mnt)[A-Za-z]:[/\\] and not ^/ heuristics for simplicity.
---Returns `nil` when OS mount/distro resolution (`wslpath -w`) is required.
---(e.g. WSL root-relative paths like `/home/u/f` or `/etc/hosts`).
---
---Example:
---
---```lua
---toPathW([[/c/Users/u/f]])          --> [[C:\Users\u\f]]
---toPathW([[/mnt/c/Users/u/f]])      --> [[C:\Users\u\f]]
---toPathW([[C:/Users/u/f]])          --> [[C:\Users\u\f]]
---toPathW([[C:\Users\u\f]])          --> [[C:\Users\u\f]]
---toPathW([[//server/share]])        --> [[\\server\share]]
---toPathU([[\\wsl.localhost\Arch]])  --> nil
---toPathW([[/de/u/f]])               --> nil
---toPathW([[/home/u/f]])             --> nil
---```
---
---@param p string? Arbitrary Path
---@return string? Windows path (\\dns_or_ip\... for UNC and C:\... for dos) xor unsupported (nil)
M.toPathW = function(p)
  if not p or p == '' then return '' end
  -- 0. UNC path: convert '/' to '\' and return ([\/]server[\/]... => \\server\...)
  if p:match('^[/\\][/\\]') then
    return (p:gsub('/', '\\'))
  end
  -- 1. Windows dos/drive path: normalize slashes and return (C:/xx or C:\xx => C:\xx)
  if p:match('^[A-Za-z]:[/\\]') then
    return (p:gsub('/', '\\'))
  end
  -- All valid Windows drive paths handled.
  -- 2. Reject drive-relative paths (C:foo) and invalid ones (DEV:\foo).
  if p:match('^[^/\\]+:') then
    return nil
  end
  -- 3. MSYS2/cygwin or WSL path: direct conversion and return (/mnt/c/Users/,/d/code => C:\,D:\code)
  local norm = p:gsub('^/mnt/', '/')
  local drive, rest = norm:match('^/([A-Za-z])/(.*)$')
  if drive then
    return drive:upper() .. ':\\' .. rest:gsub('/', '\\')
  end
  -- 4. relative path: normalize (./relative, relative/ => .\relative, relative\)
  if not p:match('^/') then
    return (p:gsub('/', '\\'))
  end
  -- 5. not ^//, but matching ^/ => unixish path needing further mount path inspection
  return nil
end

return M

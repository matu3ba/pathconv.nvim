# pathconv.nvim

Flexible library for developers on Windows to solve common path conversion
problems without process overhead.
User is responsible to understand and use lua functions correctly.
When in doubt, copy paste implementation and tests.

Supported are
* MSYS2/cygwin paths
* WSL/Unix paths
* Windows basic UNC paths, both for windows and UNC-mounted in WSL
* Windows and Unix relative paths (except for unsupported ones)
* Windows dos/drive paths (via heuristics)

Unsupported are
* Windows Drive-relative paths (C:foo)
* Windows Root Local Device paths (\\?\...)
* Windows extended-length paths (\\?\UNC\...)
* Windows Win32 Local Device paths: named pipes, physical drives (\\.\PhysicalDrive0, COM ports)
* Windows NT Object Manager/NTDLL paths (\??\...)

Glorious Windows path handling details
* https://projectzero.google/2016/02/the-definitive-guide-on-win32-to-nt.html
* https://fekir.info/post/windows-paths-what-a-mess/#_windows-does-not-support-paths-with-did-i-really-test-them

## Requirements

To my knowledge no requirements except a recentish neovim for the tests.

## Usage

Lazy
```
{ 'matu3ba/pathconv.nvim', branch = 'main', lazy = true },
```

See code

## Development

```sh
nvim --headless --clean -l test/test_runner.lua
DEBUG=1 nvim --headless --clean -l test/test_runner.lua
find . -name "*.lua" | entr -c nvim --headless --clean -l test/test_runner.lua
./nvim.sh
stylua --check .
```


### Config

Lazy
```lua
-- ~/.config/nvim/lua/my_plugins.lua
{
  { 'matu3ba/pathconv.nvim', branch = 'main', lazy = true, dev = true },
}

-- $cat ~/.config/nvim/init.lua | grep -A 7 lazy_opts
local lazy_opts = {
  rocks = { enabled = false },
  lockfile = vim.fn.expand '~/dotfiles/.config/nvim/lazy-lock.json',
  dev = {
    path = '~/my',
    fallback = true,
  },
}
require('lazy').setup('my_plugins', lazy_opts)
-- (omitted)
```

## Design

Layered design
Layer | File                      | Functionality
----  | -----                     | -----
0     | lua/pathconv/l0_pure.lua  | Pure path conversion functions.
0     | lua/pathconv/l0_proc.lua  | Process usage of wlspath and cygpath for path conversion.
1     | lua/pathconv/l1_api.lua   | API to combine pure and extern process dependencies.

## Plans
* None. Library feels finished. Practical neovim use cases needed to add the more cursed Windows path conversion routines.

## Inspiration
1. Mostly inspired by the horrors of switching between various Windows environments
   * No more stupid path adjustements.
2. Looking into what I could find and was disappointed nothing simple to copy-paste exists.

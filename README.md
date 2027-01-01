# dotfiles

Personal dotfiles for a terminal-based Linux (Wayland) workflow. Each top-level directory holds the configuration for one tool, laid out to mirror its location under `~/.config/`.

## Structure

```
fastfetch/config.jsonc             -> ~/.config/fastfetch/config.jsonc
fish/config.fish                   -> ~/.config/fish/config.fish
fish/completions/*.fish            -> ~/.config/fish/completions/*.fish
ghostty/config                     -> ~/.config/ghostty/config
helix/config.toml                  -> ~/.config/helix/config.toml
kitty/kitty.conf                   -> ~/.config/kitty/kitty.conf
kitty/themes/mocha.conf            -> ~/.config/kitty/themes/mocha.conf
nushell/config.nu                  -> ~/.config/nushell/config.nu
nushell/env.nu                     -> ~/.config/nushell/env.nu
nvim/init.lua                      -> ~/.config/nvim/init.lua
nvim/lua/config/autocmds.lua       -> ~/.config/nvim/lua/config/autocmds.lua
nvim/lua/config/highlights.lua     -> ~/.config/nvim/lua/config/highlights.lua
nvim/lua/config/keymaps.lua        -> ~/.config/nvim/lua/config/keymaps.lua
nvim/lua/config/options.lua        -> ~/.config/nvim/lua/config/options.lua
nvim/lua/config/plugins.lua        -> ~/.config/nvim/lua/config/plugins.lua
nvim/lua/config/lsp/init.lua       -> ~/.config/nvim/lua/config/lsp/init.lua
nvim/lua/config/lsp/completion.lua -> ~/.config/nvim/lua/config/lsp/completion.lua
nvim/lua/config/lsp/keymaps.lua    -> ~/.config/nvim/lua/config/lsp/keymaps.lua
nvim/lua/dashboard/init.lua        -> ~/.config/nvim/lua/dashboard/init.lua
nvim/lua/picker/init.lua           -> ~/.config/nvim/lua/picker/init.lua
nvim/lua/picker/ui.lua             -> ~/.config/nvim/lua/picker/ui.lua
nvim/lua/picker/search.lua         -> ~/.config/nvim/lua/picker/search.lua
nvim/lua/util.lua                  -> ~/.config/nvim/lua/util.lua
nvim/lsp/ty.lua                    -> ~/.config/nvim/lsp/ty.lua
nvim/lsp/ruff.lua                  -> ~/.config/nvim/lsp/ruff.lua
nvim/lsp/rust_analyzer.lua         -> ~/.config/nvim/lsp/rust_analyzer.lua
nvim/lsp/clangd.lua                -> ~/.config/nvim/lsp/clangd.lua
tmux/tmux.conf                     -> ~/.config/tmux/tmux.conf
yazi/theme.toml                    -> ~/.config/yazi/theme.toml
yazi/catppuccin-mocha.tmTheme      -> ~/.config/yazi/catppuccin-mocha.tmTheme
```

## Tools

- **fish** — primary shell. `config.fish` initializes the Starship prompt (skipped when not installed), disables the welcome greeting, aliases `ft` to `fastfetch` and `vim` to `nvim`, and sets `EDITOR=nvim` when installed. Completions for `gc` and `gitcode` are machine-local and git-ignored. The cargo env comes from rustup's own `conf.d/rustup.fish` drop-in (git-ignored).
- **Nushell** — optional secondary shell (opt-in in `bootstrap.sh`), after fish in the tmux auto-detect order. `config.nu` initializes the Starship prompt, hides the banner, aliases `ft` to `fastfetch` and `vim` to `nvim`, and sources `~/.cargo/env.nu`. `env.nu` sets `$env.EDITOR` to `nvim` when it is installed.
- **tmux** — prefix `C-Space`, default shell auto-detected at server start (fish → nu → zsh, falling back to `/bin/sh`), mouse on, 1-based indexing, extended keys (CSI-u), `allow-passthrough` for Yazi image previews (Kitty protocol), Alt-hjkl pane navigation, vi copy mode piping to `wl-copy`, 10ms escape-time, 10000-line scrollback, and `display-popup` bindings (`C-p` shell, `g` lazygit, `v` nvim, `/` command menu) at 90% size. True color (`*:RGB` terminal feature) and focus events are enabled.
- **Helix** — `catppuccin_mocha` theme, relative line numbers, mouse disabled, cursor shapes per mode, soft-wrap enabled with the wrap indicator hidden.
- **Neovim** (0.13+) — catppuccin theme (mocha) by default via the `catppuccin/nvim` plugin installed with the built-in `vim.pack` (no external plugin manager), with `transparent_background` and transparent floats enabled so Ghostty/Kitty background opacity and blur show through editor windows and the picker; if plugin installation or loading fails, startup falls back to Neovim's default colorscheme and continues normally.
  - **LSP** — Python (`ty` for type checking/completion plus `ruff` for lint and whole-file/selection formatting), Rust (`rust_analyzer`) and C/C++ (`clangd`): per-server configs live in `lsp/<server>.lua` and are enabled via built-in `vim.lsp.enable` (no `nvim-lspconfig`). Python diagnostics are deduplicated between `ty` and `ruff`: ruff ignores `F821` via `init_options.settings` (ruff applies lint overrides from `initialize`'s `initializationOptions.settings`) so undefined names come only from ty (`unresolved-reference`), and `lsp/ty.lua` filters ty's code-less `Unnecessary` IDE hints out of pull `textDocument/diagnostic` reports so unused imports/variables (`F401`/`F841`) come only from Ruff. `lsp/ty.lua` falls back to the file's directory as root when no root marker matches, so standalone scripts outside the current working directory still get ty diagnostics. Buffer keymaps also resync on `client/registerCapability` / `client/unregisterCapability` for ruff/ty because dynamically registered formatting capabilities arrive after `LspAttach`. `<leader>lf` range formatting works for Python (Ruff) and C/C++ (clangd), while rust-analyzer supports whole-buffer formatting only.
  - **Completion** — built-in `vim.lsp.completion`: triggers on server trigger characters, from the 2nd ASCII keyword character of a word (60ms debounce), and manually via `<C-Space>` (`C-Space C-Space` in tmux via its `C-Space` prefix and `send-prefix`). The completion popup uses Neovim's default keys (`<C-y>` accepts, `<C-n>`/`<C-p>` or arrows select, `<C-e>` closes, and `<Tab>`/`<S-Tab>` jump active snippet placeholders; no custom `Tab`/`Enter` mappings).
  - **Keybindings** — leader is Space. Buffer-local LSP maps (`gd`, `gD`, `<leader>ld` diagnostic float, `<leader>lq` buffer diagnostic list, `<leader>lQ` project diagnostic quickfix list, and `<leader>lf` normal/visual format with a 3s timeout when the server supports the respective method; character selections include the cursor character and block selections format the covered line range) are kept in sync with attached clients' capabilities and removed once unsupported; when the last completion client detaches, `<C-Space>` completion and the keyword-trigger autocmd are also removed. Neovim's built-in `grn`, `gra`, `grr`, `gri`, `grt`, `gO`, `K`, `<C-s>`, `[d`/`]d`, and `[b`/`]b` also work. Global maps: `<leader>ff` find files, `<leader>fr` recent files (readable, deduplicated entries from `v:oldfiles`, bounded by the `shada` file-mark limit, `'100` by default), `<leader>fb` open buffers, and `<leader>fg` live grep from any buffer (find/recent also on the start page), visual `<`/`>` indent and keep selection, `<Esc>` in normal mode clears search highlight (`hlsearch` on), and `<Esc><Esc>` in terminal mode exits to normal mode.
  - **Options & autocmds** — hybrid relative line numbers, `cursorline`, `splitkeep=screen`, `updatetime=250`, and `scrolloff`/`sidescrolloff=8`. Yanked text is highlighted (`TextYankPost`) and `help`/`qf`/`man` windows close with `q`. Indentation: 4 spaces with `expandtab` and no `smartindent`; Lua defaults to 2 spaces via a `FileType` setting (project `.editorconfig` files can still override it via Neovim's built-in EditorConfig).
  - **Start page** — hand-written (`lua/dashboard/init.lua`, no plugin) in the empty buffer on a bare `nvim` launch: centred banner with a theme-accent gradient (mauve→blue under catppuccin), cwd/version line, and a menu (`n` new file, `f` find file, `r` recent files, `c` open config, `q` quit). Skips when files, `-c`/`--cmd`/`+cmd`, stdin (`-`), or a session are given; `let g:dotfiles_dashboard_skip = 1` disables it. Its windows use fixed chrome-less window options and restore the configured global defaults on buffer switch, splits, or buffer wipe. Shared dashboard and picker highlight groups live in `lua/config/highlights.lua` and are derived from the active colorscheme's resolved highlight groups (no catppuccin Lua dependency), reapplied on every `ColorScheme` regardless of whether the start page was shown or later wiped.
  - **File search** — asynchronous (`lua/picker/search.lua`), streams batches into a picker that opens immediately with a loading indicator, restarts if invoked again while running, cancels the search when the picker closes, and closes the picker (cancelling its search and cleaning up state) when the originating window closes or switches to another buffer (even if that buffer stays visible in another split). Uses fd, ripgrep, or Git with a dependency-free directory-scan fallback when unavailable or failing, and no result-count cap.
  - **Picker UI** — shared floating picker (`lua/picker/ui.lua`, string helpers in `lua/util.lua`) is a singleton (opening a picker or new-file prompt closes any open one). Live fuzzy filter input debounced by 25ms and flushed on confirm/move (whitespace-separated subsequence tokens ranked by exact substring matches, file-name hits, compact runs, and shorter paths; matched characters are highlighted; selection resets to the top match on query change and is kept on the same item across streaming batches, with unchanged-query batches scoring only appended items and merging into the sorted results). Prompt and list share one rounded card frame: the prompt bottom divider line carries the centered count, a single list key-hint footer sits on the bottom border, and the ` ❯ ` prompt marker aligns with the 3-space row padding. Rendering is limited to visible rows (up to 25 items, fewer on short screens), with `gg`/`G` and mouse wheel in the list window operating on the full logical result set.
  - **Buffers** — sorts listed buffers by last use with `[+]` on modified buffers.
  - **Live grep** — `require("picker").grep()` (`lua/picker/search.lua` `grep` handle) runs `rg --json` regex queries on a 50ms input debounce via external query mode (no client-side fuzzy filtering), cancelling each superseded process and streaming results with a single result count in the divider (`N`, or `N…` while running). Dispatching a new query immediately clears superseded results and shows `Searching…` with a `…` count while running; in-flight batches from an older search cannot cancel a pending input debounce or overwrite it. `<CR>` (or moving selection) while a query change is still pending flushes that query immediately and keeps the picker open; on results matching the current prompt `<CR>` opens the file at the match line/column. Rows show the path, a teal `:line:` number, and line content with matched text highlighted using ripgrep's exact submatch byte offsets (so ripgrep-only regex syntax such as `foo|bar` highlights accurately); long lines are cut on the left when needed so a far-right match stays visible and partially cut-off matches are not highlighted; ripgrep exit code 1 means no matches and code 2 shows `Invalid pattern`.
- **fastfetch** — JSONC module list with the official JSON schema referenced via `$schema`.
- **Yazi** — Catppuccin Mocha theme (vendored from [catppuccin/yazi](https://github.com/catppuccin/yazi), lavender accent) with the matching syntax-highlighting theme from [catppuccin/bat](https://github.com/catppuccin/bat).
- **Ghostty** — Cascadia Code NF (Nerd Font), `fish` as the shell, background blur with 0.85 opacity (compositor support required), and the Catppuccin Mocha theme.
- **Kitty** — Cascadia Code NF (Nerd Font) with auto-detected bold/italic, `fish` as the shell, hidden titlebar (shadow kept for resizing), background blur with 0.85 opacity (COSMIC supports `org.kde.KWin.Blur`), and the Catppuccin Mocha theme (vendored from [catppuccin/kitty](https://github.com/catppuccin/kitty)).

Editors share the **Catppuccin** (Mocha) theme.

## Requirements

- fish (Nushell optional), Starship, tmux, Neovim ≥ 0.13, fastfetch, Ghostty or Kitty
- LSP servers on `PATH`: `ty` (`ty server` for Python type checking), `ruff` (`ruff server` for Python lint/format), `rust-analyzer`, `clangd`
- Wayland clipboard: `wl-copy` (for tmux copy mode)
- Optional: Yazi (tmux command-menu entry and image previews via tmux `allow-passthrough`); btop and lazygit for tmux popups; fd or ripgrep for faster file searches (ripgrep is optional overall but required for `<leader>fg` live grep)

## Installation

### Fedora

On a recent Fedora installation (dnf5), run the dependency bootstrap, which installs everything above and then runs `install.sh` automatically:

```sh
./bootstrap.sh
```

It enables the `scottames/ghostty`, `lihaohong/yazi` and `dejan/lazygit` COPR repositories, installs all other default tools from the official Fedora repos (including `cascadia-code-nf-fonts` for the Cascadia Code NF font, plus `fd-find`, `ripgrep`, `ruff`, `ty`, and `nodejs` by default), installs Starship via its official installer (not packaged in Fedora) and rust-analyzer via `rustup component add` (installing rustup itself when missing), and warns when Neovim is older than 0.13. Nushell is not installed by default; pass `--with nushell` to include it. It is idempotent and requires `sudo`. Before changing the system it prints the installation plan (COPR repositories, dnf packages, and the nushell/Starship/rust-analyzer actions) and asks for confirmation; pass `-y`/`--yes` to skip the prompt, which is required for non-interactive runs. Changing the login shell to fish (`chsh`) is left as an optional manual step.

Pass `--skip` to exclude components by package name, plus `starship` and `rust-analyzer` (skips the whole rustup step); skipping `ghostty`, `yazi` or `lazygit` also skips its COPR repository. `--with` accepts opt-in packages (currently only `nushell`); `--skip` takes precedence if both are given for the same package. Unknown names are rejected. Config symlinking follows availability: `install.sh` skips tools whose command is not on `PATH`, so tools left uninstalled (including via `--skip`) are not configured; skipping an already-installed tool still links its config:

```sh
./bootstrap.sh --skip ghostty,kitty --skip ruff --with nushell
```

### Manual deployment

Run the install script to symlink every tool directory into `~/.config/`. Tools whose command is not on `PATH` are skipped (`nushell` is detected via `nu`, `helix` via `hx`); pass `--all` to link everything regardless. It is idempotent; anything already at the destination is backed up as `*.bak.<timestamp>` first, and only the 3 most recent backups per tool are kept. The installer intentionally targets `~/.config`; custom `XDG_CONFIG_HOME` locations are not supported because Yazi's syntax theme uses a static absolute path:

```sh
./install.sh
```

Or deploy manually by symlinking a tool directory into `~/.config/`, e.g.:

```sh
ln -s ~/.dotfiles/helix ~/.config/helix
```

Notes:

- The first Neovim launch clones `vim.pack` plugins (needs network; if cloning fails, Neovim starts with the default colorscheme).
- `nushell/history.txt` and `fish/fish_variables` are machine-local and git-ignored; `nvim/nvim-pack-lock.json` is generated by `vim.pack` and also git-ignored.

## Verifying changes

- tmux: `tmux source-file ~/.config/tmux/tmux.conf` (or prefix + `r`)
- Nushell: start a new `nu` session or `source` the file
- fish: `fish -n ~/.config/fish/config.fish` (syntax check) or start a new `fish` session
- Helix: `hx --health`
- Neovim: `nvim --headless -u NONE '+lua for _, f in ipairs(vim.fn.glob("nvim/**/*.lua", false, true)) do assert(loadfile(f)) end' +qa` (syntax check); full config load smoke test (run from repo root): `nvim --headless -i NONE --cmd 'lua vim.opt.runtimepath:prepend(vim.fn.getcwd() .. "/nvim")' -u nvim/init.lua '+lua assert(vim.g.mapleader == " " and vim.bo.tabstop == 4)' '+qa!' </dev/null`
- fastfetch: run `fastfetch`
- Ghostty: `ghostty +validate-config --config-file=ghostty/config`

## Documentation checks

This file is the single source of truth for repository structure, tool behavior, dependencies, installation, deployment, and verification. `AGENTS.md` contains only agent-specific workflows and editing constraints.

Review configuration changes against both `README.md` and `AGENTS.md`, and keep applicable documentation updates in the same commit. Enable the versioned Git hooks once after cloning:

```sh
git config core.hooksPath .githooks
```

The pre-commit hook requires both documents to be staged when tool configurations or `install.sh` change. If a review confirms that the documentation is unaffected, use `SKIP_DOCS_CHECK=1 git commit` and explain why in the commit message.

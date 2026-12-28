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
nvim/lua/dashboard/init.lua        -> ~/.config/nvim/lua/dashboard/init.lua
nvim/lua/dashboard/picker.lua      -> ~/.config/nvim/lua/dashboard/picker.lua
nvim/lua/dashboard/search.lua      -> ~/.config/nvim/lua/dashboard/search.lua
nvim/lua/config/options.lua        -> ~/.config/nvim/lua/config/options.lua
nvim/lua/config/plugins.lua        -> ~/.config/nvim/lua/config/plugins.lua
nvim/lua/config/lsp/init.lua       -> ~/.config/nvim/lua/config/lsp/init.lua
nvim/lua/config/lsp/completion.lua -> ~/.config/nvim/lua/config/lsp/completion.lua
nvim/lua/config/lsp/keymaps.lua    -> ~/.config/nvim/lua/config/lsp/keymaps.lua
nvim/lsp/pyright.lua               -> ~/.config/nvim/lsp/pyright.lua
nvim/lsp/rust_analyzer.lua         -> ~/.config/nvim/lsp/rust_analyzer.lua
nvim/lsp/clangd.lua                -> ~/.config/nvim/lsp/clangd.lua
tmux/tmux.conf                     -> ~/.config/tmux/tmux.conf
yazi/theme.toml                    -> ~/.config/yazi/theme.toml
yazi/catppuccin-mocha.tmTheme      -> ~/.config/yazi/catppuccin-mocha.tmTheme
```

## Tools

- **fish** — primary shell. `config.fish` initializes the Starship prompt (skipped when not installed), disables the welcome greeting, aliases `ft` to `fastfetch` and `vim` to `nvim`, and sets `EDITOR=nvim` when installed. Completions for `gc` and `gitcode` are machine-local and git-ignored. The cargo env comes from rustup's own `conf.d/rustup.fish` drop-in (git-ignored).
- **Nushell** — secondary shell, after fish in the tmux auto-detect order. `config.nu` initializes the Starship prompt, hides the banner, aliases `ft` to `fastfetch` and `vim` to `nvim`, and sources `~/.cargo/env.nu`. `env.nu` sets `$env.EDITOR` to `nvim` when it is installed.
- **tmux** — prefix `C-Space`, default shell auto-detected at server start (fish → nu → zsh, falling back to `/bin/sh`), mouse on, 1-based indexing, extended keys (CSI-u), `allow-passthrough` for Yazi image previews (Kitty protocol), Alt-hjkl pane navigation, vi copy mode piping to `wl-copy`, 10ms escape-time, 10000-line scrollback, and `display-popup` bindings (`C-p` shell, `g` lazygit, `v` nvim, `/` command menu) at 90% size. True color (`*:RGB` terminal feature) and focus events are enabled.
- **Helix** — `catppuccin_mocha` theme, relative line numbers, mouse disabled, cursor shapes per mode, soft-wrap enabled with the wrap indicator hidden.
- **Neovim** (0.13+) — catppuccin theme (mocha) via the `catppuccin/nvim` plugin installed with the built-in `vim.pack`. LSP for Python (`pyright`), Rust (`rust_analyzer`) and C/C++ (`clangd`): per-server configs live in `lsp/<server>.lua` and are enabled via built-in `vim.lsp.enable` (no `nvim-lspconfig`). Built-in auto-completion (`vim.lsp.completion`): triggers on server trigger characters, from the 2nd keyword character of a word, and manually via `<C-Space>` (`C-Space C-Space` in tmux via its `C-Space` prefix and `send-prefix`); `Tab`/`S-Tab` cycle items or jump between active snippet placeholders, `Enter` confirms. Buffer-local LSP keybindings (`gd`, `gD`, `<leader>ld` diagnostics, and `<leader>lf` normal/visual format when the server supports the respective method; leader is Space). Hybrid relative line numbers. Indentation: 4 spaces. A hand-written start page (`lua/dashboard/`, no plugin) in the empty buffer on a bare `nvim` launch: centred banner with a mauve→blue gradient, cwd/version line, and a menu (`n` new file, `f` find file, `r` recent files, `c` open config, `q` quit); skips when files, `-c`/`+cmd` or a session are given, and `let g:dotfiles_dashboard_skip = 1` disables it. File search is asynchronous (cancelled on leaving the start page or closing its window), using fd, ripgrep, or Git with a dependency-free fallback and no result-count cap. Find and recent files share a centered Catppuccin floating picker with file icons, a live filter input (selection resets to the top match on query change), and rendering limited to visible rows.
- **fastfetch** — JSONC module list with the official JSON schema referenced via `$schema`.
- **Yazi** — Catppuccin Mocha theme (vendored from [catppuccin/yazi](https://github.com/catppuccin/yazi), lavender accent) with the matching syntax-highlighting theme from [catppuccin/bat](https://github.com/catppuccin/bat).
- **Ghostty** — Cascadia Code NF (Nerd Font), `fish` as the shell, background blur with 0.85 opacity (compositor support required), and the Catppuccin Mocha theme.
- **Kitty** — Cascadia Code NF (Nerd Font) with auto-detected bold/italic, `fish` as the shell, hidden titlebar (shadow kept for resizing), background blur with 0.85 opacity (COSMIC supports `org.kde.KWin.Blur`), and the Catppuccin Mocha theme (vendored from [catppuccin/kitty](https://github.com/catppuccin/kitty)).

Editors share the **Catppuccin** (Mocha) theme.

## Requirements

- fish, Nushell, Starship, tmux, Neovim ≥ 0.13, fastfetch, Ghostty or Kitty
- LSP servers on `PATH`: `pyright-langserver`, `rust-analyzer`, `clangd`
- Wayland clipboard: `wl-copy` (for tmux copy mode)
- Optional: Yazi (tmux command-menu entry and image previews via tmux `allow-passthrough`); fd or ripgrep for faster Dashboard file searches; btop and lazygit for tmux popups

## Installation

### Fedora

On a recent Fedora installation (dnf5), run the dependency bootstrap, which installs everything above and then runs `install.sh` automatically:

```sh
./bootstrap.sh
```

It enables the `scottames/ghostty`, `lihaohong/yazi` and `dejan/lazygit` COPR repositories, installs all other tools from the official Fedora repos (including `cascadia-code-nf-fonts` for the Cascadia Code NF font), installs Starship via its official installer (not packaged in Fedora), Pyright via `npm install -g --prefix ~/.local` (user-level, no sudo; `~/.local/bin` must be on `PATH` for Neovim to find `pyright-langserver`) and rust-analyzer via `rustup component add` (installing rustup itself when missing), and warns when Neovim is older than 0.13. It is idempotent and requires `sudo`. Before changing the system it prints the installation plan (COPR repositories, dnf packages, and the Starship/Pyright/rust-analyzer actions) and asks for confirmation; pass `-y`/`--yes` to skip the prompt, which is required for non-interactive runs. Changing the login shell to fish (`chsh`) is left as an optional manual step.

Pass `--skip` to exclude components by package name, plus `starship`, `pyright` and `rust-analyzer` (skips the whole rustup step); skipping `ghostty`, `yazi` or `lazygit` also skips its COPR repository. Unknown names are rejected. Config symlinking follows availability: `install.sh` skips tools whose command is not on `PATH`, so tools left uninstalled (including via `--skip`) are not configured; skipping an already-installed tool still links its config:

```sh
./bootstrap.sh --skip ghostty,kitty --skip pyright
```

### Manual deployment

Run the install script to symlink every tool directory except `helix/` into `~/.config/`. Tools whose command is not on `PATH` are skipped (`nushell` is detected via `nu`); pass `--all` to link everything regardless. It is idempotent; anything already at the destination is backed up as `*.bak.<timestamp>` first, and only the 3 most recent backups per tool are kept. The installer intentionally targets `~/.config`; custom `XDG_CONFIG_HOME` locations are not supported because Yazi's syntax theme uses a static absolute path:

```sh
./install.sh
```

Or deploy manually by symlinking a tool directory into `~/.config/`, e.g.:

```sh
ln -s ~/.dotfiles/helix ~/.config/helix
```

Notes:

- The first Neovim launch clones `vim.pack` plugins (needs network).
- `nushell/history.txt` and `fish/fish_variables` are machine-local and git-ignored.

## Verifying changes

- tmux: `tmux source-file ~/.config/tmux/tmux.conf` (or prefix + `r`)
- Nushell: start a new `nu` session or `source` the file
- fish: `fish -n ~/.config/fish/config.fish` (syntax check) or start a new `fish` session
- Helix: `hx --health`
- Neovim: `nvim --headless -u NONE '+lua for _, f in ipairs(vim.fn.glob("nvim/**/*.lua", false, true)) do assert(loadfile(f)) end' +qa` (syntax check)
- fastfetch: run `fastfetch`
- Ghostty: `ghostty +validate-config --config-file=ghostty/config`

## Documentation checks

This file is the single source of truth for repository structure, tool behavior, dependencies, installation, deployment, and verification. `AGENTS.md` contains only agent-specific workflows and editing constraints.

Review configuration changes against both `README.md` and `AGENTS.md`, and keep applicable documentation updates in the same commit. Enable the versioned Git hooks once after cloning:

```sh
git config core.hooksPath .githooks
```

The pre-commit hook requires both documents to be staged when tool configurations or `install.sh` change. If a review confirms that the documentation is unaffected, use `SKIP_DOCS_CHECK=1 git commit` and explain why in the commit message.

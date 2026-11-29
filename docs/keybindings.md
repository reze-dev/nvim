# Keybindings

`Space` is the leader. Each suffix below follows `Space` unless shown standalone or marked buffer-local. Press `Space` and wait (300 ms) for Which-key, press `Space ?` for buffer-local maps, or search active bindings with `Space f k`.

## Find, explore, Harpoon and buffers

| Keys after Space | Action |
| --- | --- |
| `ff` (`pf`), `fg` (`pg`), `fG` | Find files, live grep, tracked Git files in project |
| `fb`, `fr`, `fp` (`pp`), `fj`, `fm` | Buffers, recent files, switch project, jumps, marks |
| `f/`, `fw`, `fh`, `fc`, `fk` | Buffer lines, word under cursor, help, commands, keymaps |
| `fd`, `fs`, `fS` | Diagnostics, document symbols, workspace symbols |
| `ft`, `fT` | TODO list (Trouble), TODO/FIX/FIXME (quickfix) |
| `Space` | Resume last Snacks picker |
| `e`, `E`, `fe` (`pe`), `fR` | Oil current dir, Oil float, Oil project root, Oil via SSH |
| `a` / `ha`, `hh`, `hr`, `hf` | Add Harpoon mark, toggle menu, remove mark, pick marked file |
| `1`–`5`, `h1`–`h9` | Select Harpoon slot (statusline shows active `H:<n>`) |
| `bd`, `bD` | Close buffer keeping splits, force close buffer keeping splits |
| `bp`, `bx`, `br`, `bl` | Pin buffer, close others, close right, close left |
| `qs` (`ss`), `ql` (`sl`), `qd` (`sd`) | Restore session, restore last session, stop saving session |
| `w`, `qw`, `qq`, `Q`, `L` | Save, close split, quit window, confirm quit all, `vim.pack` status |
| `\|`, `-` | Vertical split, horizontal split |

Standalone navigation: `-` opens Oil on parent directory, `Ctrl-e` toggles Harpoon menu, `[h` / `]h` step Harpoon marks, `[b` / `]b` cycle Bufferline, `H` / `L` call `:bprevious` / `:bnext`, `Ctrl-h/j/k/l` move across Neovim splits and tmux panes, and `Ctrl-Arrow` resizes splits.

Inside Oil: `Enter` opens/descends, `-` opens parent, `_` opens cwd, `Ctrl-v` / `Ctrl-s` / `Ctrl-t` open vsplit / split / tab, `Ctrl-p` previews, `Ctrl-r` refreshes, `g.` toggles dotfiles, `gs` sorts, `gx` opens externally, `` g\ `` toggles trash, `` ` `` sets cwd, `~` sets tcd, `q` / `Ctrl-c` closes Oil, `g?` shows Oil help.

Inside Harpoon's quick menu: edit lines and `:w` to reorder or delete entries; press `Ctrl-v`, `Ctrl-s`, or `Ctrl-t` to open the highlighted mark in a vertical split, horizontal split, or tab.

## Code, LSP, build and tasks

| Keys | Action |
| --- | --- |
| `gd`, `gD`, `grr`, `gri`, `K` | Definition, declaration, references, implementation, hover |
| `Space D`, `Space li`, `Space lo` | Type definition, incoming calls, outgoing calls |
| `Space lt`, `Space lT`, `Space lk` | Subtypes, supertypes, signature help |
| `Space ca`, `Space cr` / `rn` / `F2`, `Space ll` | Code action, rename symbol, run codelens |
| `Space lh` / `ui`, `Space lwa`, `Space lwr`, `Space lwl` | Toggle inlay hints; add, remove or list workspace folders |
| `Space lp` (Python buffer) | Select project Python interpreter (`:PythonInterpreter`) |
| `Space ld` / `cd`, `[d` / `]d`, `[e` / `]e` | Line diagnostics, previous/next diagnostic, previous/next error |
| `Space xx`, `Space xX`, `Space xs`, `Space xl` | Diagnostics, buffer diagnostics, symbols, LSP references (Trouble) |
| `Space xL`, `Space xQ`, `[q` / `]q` | Location list, quickfix list (Trouble), quickfix traversal |
| `Space cb`, `Space cB`, `Space cR`, `Space ck` | Build (`:Build`), stop (`:BuildStop`), run (`:Run`), pick task (`:Tasks`) |
| `Space cf`, `Space cl`, `Space uf` | Format buffer/selection, lint (`:Lint`), toggle format-on-save |
| `Space cx`, `Space cX` | Swap parameter forward/backward (Tree-sitter) |

- **Go (`Space G`):** `t` test package, `f` test function, `c` coverage, `a` / `r` add/remove struct tags, `i` implement interface, `e` `if err` boilerplate, `l` `golangci-lint`, `d` / `D` start/stop debug, `v` `go vet`, `g` `go generate`, `m` `go mod tidy`.
- **Rust (`Space r`):** `e` expand macro, `c` open `Cargo.toml`, `p` parent module, `d` render diagnostic, `r` runnables, `t` testables, `m` rebuild proc macros, `k` / `j` move item up/down, `a` code action, `h` hover actions, `J` join lines, `O` open docs.rs, `C` flyCheck (Clippy), `D` debuggables.
- **C/C++ (`Space c`):** `h` switch source/header, `t` type hierarchy, `m` memory usage, `s` symbol info, `A` view AST.

## Test, terminal and debug

| Keys after Space | Action |
| --- | --- |
| `tt`, `tf`, `ta`, `tl` | Nearest test, current file, project root, rerun last |
| `td`, `tS`, `to`, `ts`, `tw`, `tO` | Debug nearest (DAP), stop, open output, summary, watch, output panel |
| `db` / `F9`, `dB`, `dx`, `dL` | Toggle breakpoint, conditional breakpoint, clear breakpoints, logpoint |
| `dc` / `F5`, `dC`, `di` / `F11`, `do` / `F10`, `dO` / `Shift-F11` | Continue/launch, run to cursor, step into, step over, step out |
| `dp`, `dr`, `dl`, `dt` | Pause, restart, run last session, terminate |
| `du`, `de`, `dw`, `dR` | Toggle DAP View, add expression/watch, hover inspect, toggle REPL |

`[T` / `]T` jump between failed Neotest cases. `Ctrl-/` toggles the floating project terminal; `Space th` and `Space tv` toggle horizontal/vertical project terminals. In terminal mode, `Esc Esc` returns to Normal mode.

## Git, UI toggles and editing

| Keys | Action |
| --- | --- |
| `[g` / `]g`, `ih` | Previous/next git hunk, select hunk text object |
| `Space gs` / `gr`, `gS` / `gR`, `gu` | Stage/reset hunk, stage/reset buffer, undo stage hunk |
| `Space gp`, `gb`, `gB`, `gd`, `gD` | Preview hunk, blame line, toggle inline blame, diff this, diff `~` |
| `Space gc`, `gH`, `gt`, `gg`, `gl` | Commits, file history, git status, Lazygit, Lazygit log |
| `Space ut`, `un`, `uh`, `up`, `uw` | Live Base46 theme picker, dismiss notifications, Hardtime, Precognition, trim-whitespace toggle |
| `Space uu` | Toggle Neovim 0.13 built-in `:Undotree` (`nvim.undotree`, lazy-loaded) |
| `Space snl`, `snh`, `sna`, `snd` | Last message, notification history, all messages, dismiss notifications |
| `Space nh` / `Esc`, `Space Ctrl-a` | Clear search highlight, select all |
| `Ctrl-d/u`, `n/N`, `J`, `Space p` / `Space d` (Visual) | Centered scroll/search, join lines keeping cursor, paste/delete using blackhole register |
| `ys`, `ds`, `cs`, `sf`, `sF`, `sh` | Surround (`mini.surround`) |
| `[f` / `]f`, `[c` / `]c`, `[a` / `]a`, `[F` / `]F`, `[C` / `]C` | Structural jumps (`mini.ai` / Tree-sitter textobjects) |
| `[t` / `]t`, `Ctrl-Space`, Visual `Backspace` | TODO jumps, incremental Treesitter selection |
| Visual/operator `s/S/R`, operator `r`, Cmdline `Ctrl-s` | Flash jump, Treesitter select, Treesitter search, remote Flash, toggle Flash search |

In Insert mode: `jk` exits Insert mode, `Ctrl-Space` toggles completion/docs, `Tab` / `Shift-Tab` select or jump snippets, `Ctrl-j/k` move items, `Enter` accepts completion (`list.selection.preselect = false` keeps `:` cmdline `:w`/`:q` safe), `Ctrl-b/f` scroll docs, `Ctrl-e` hides menu, `Alt-e` triggers fast-wrap (`nvim-autopairs`).

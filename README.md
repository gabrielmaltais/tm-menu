# tm — a tmux menu for your Claude Code sessions

**English** · [Français](README.fr.md)

A single bash file. One tmux session = one project, one window = one Claude conversation.
`tm` shows everything at a glance, lets you jump between conversations, closes them cleanly
(notes + commit/push) and warns you when a Claude is waiting for your answer. Built for keyboard **and** touch (phone).

![Main menu](docs/img/desktop-menu.png)

## What it does

- **Tree view** of sessions and windows: state (here / attached / detached), activity, and what Claude is doing
  (working, waiting, **approval requested**).
- **Quick creation**: `n` new session (pick a project, resume a conversation), `w` new window.
  Each window starts `claude --remote-control` with a dated name.
- **Clean shutdown**: `tm` asks Claude to write its notes, checks them, commits/pushes, then closes.
- **Approval alerts**: when a Claude you are not looking at asks for a permission, a popup appears.
  Approve (`a`) or deny (`d`) without leaving what you are doing.
- **Clickable tab bar**: `Ctrl+b 1-9/0` jumps to window no. N, across all sessions.
- **Live quotas**: context window, 5-hour session and weekly limit, plus whether Remote Control is on.
- **English and French**: switch from the menu (`o` → Language).

![Approval popup](docs/img/desktop-approbation.png)

## The bar

Tabs and buttons on line 1 with the clock at the far right. Line 2 shows the folder, the git branch and,
on the right, three progress bars (context of the active window, 5-hour session, weekly limit) and the
Remote Control state of the active window. After `Ctrl+b`, line 2 shows the key under each tab and button.

![Bar](docs/img/desktop-bar.png)
![Bar after Ctrl+b](docs/img/desktop-ctrlb.png)

## On a phone

The bar adapts to narrow screens: tabs, folder and git branch, then the state of the active window on the right.

| Bar | After `Ctrl+b` | Menu |
|---|---|---|
| ![Mobile bar](docs/img/mobile-barre.png) | ![Shortcuts](docs/img/mobile-ctrlb.png) | ![Narrow menu](docs/img/mobile-menu.png) |

`C` = context of the window, `S` = 5-hour session, `R●` = Remote Control on. Tap them to open the **Usage** screen.
The red `✕` closes; `+` adds a window or session; `☰` opens the menu.

| Usage | Close | Settings |
|---|---|---|
| ![Usage screen](docs/img/mobile-usage.png) | ![Close menu](docs/img/mobile-fermer.png) | ![Settings](docs/img/mobile-reglages.png) |

## Install

```bash
sudo cp tm /usr/local/bin/tm && sudo chmod +x /usr/local/bin/tm
tm        # first run: asks where your projects are, installs Ctrl+b m
```

Requires `tmux` ≥ 3.2, `bash` ≥ 5 and `claude` in the PATH. `python3` is recommended (details `i`, context bars).

The language follows your locale (`fr*` → French, otherwise English). Change it with `o` → *Language*,
or set `LANGUE=en` / `LANGUE=fr` in `~/.config/tm/config`.

### Quotas in the bar (optional)

The plan percentages (5-hour session, weekly limit) come from Claude Code's status line:

```bash
mkdir -p ~/.config/tm && cp statusline.sh ~/.config/tm/ && chmod +x ~/.config/tm/statusline.sh
```

Then in `~/.claude/settings.json`:

```json
"statusLine": { "type": "command", "command": "/path/to/.config/tm/statusline.sh" }
```

The script prints nothing in Claude and sends nothing to the model: it copies the quotas to `~/.config/tm/quota.json`.
The numbers refresh whenever a Claude replies.

## Keys

| Key | Action |
|---|---|
| `Ctrl+b m` | open the menu (popup) |
| `↵` or number | join a window |
| `n` / `w` | new session / new window |
| `f` | close (window, session, everything) |
| `e` | rename |
| `i` | detailed view of the conversation |
| `o` | settings (Remote Control, bar, alerts, language) |
| `h` | help · `q` or Esc to quit |

Config: `~/.config/tm/config`. Technical details and design history (in French): [`CLAUDE.md`](CLAUDE.md).

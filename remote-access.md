# Remote access: continue Claude Code from any device

Run Claude Code sessions on the always-on Mac mini and continue the **same live session** from the MacBook Air on any network. The mini is the durable host; the Air (or a phone) is just a terminal into it.

## Why it is built this way

- The mini stays on one WiFi (WeWork); the Air roams. Same-LAN SSH (`.local` or a local IP) fails across networks, and managed WiFi often blocks device-to-device traffic (client isolation), so a local IP gives `No route to host`.
- **Tailscale** (a mesh VPN) bridges the two over the internet, so `ssh mini` works from anywhere without port-forwarding or chasing DHCP IPs.
- **tmux** keeps sessions alive on the mini across disconnects; attaching from the Air lands you in the identical running session.
- Claude Code runs under `cc` (API key), so heavy use bills to the Enterprise API and does not hit subscription limits.

## Components

| Piece | Role |
|---|---|
| Tailscale | Connects Air and mini on any network (personal tailnet, account `23rishavsharma@`). |
| `ssh mini` / `mm mini` | Login to the mini over Tailscale. `mm` = mosh (local echo, hides relay latency); `ssh` is the fallback. |
| tmux (on the mini) | Holds durable sessions; survives disconnect and terminal close. |
| `cc` | Claude Code with the API key (no subscription limits). |
| red hostname in prompt | Starship shows `Rishavs-Mac-mini` in red only on a remote session, so you always know you are on the mini. |

## One-time setup

Already done on the current pair. Repeat this on any new machine.

### On the mini (host)

1. Install Tailscale: `brew install --cask tailscale-app` (or download from tailscale.com), open the app, sign in with your **personal** account (`23rishavsharma@`, not the Ontologize SSO).
2. System Settings: set to **never sleep** when plugged in. A sleeping mini is unreachable.
3. Enable SSH: System Settings > General > Sharing > **Remote Login** on.
4. Plain SSH with a key is used (below), not Tailscale SSH.

### On the Air (client)

1. Install Tailscale: `brew install --cask tailscale-app` (or download from tailscale.com), sign in with the **same personal** account.
2. Confirm an SSH key exists: `~/.ssh/id_ed25519`. Create one if missing: `ssh-keygen -t ed25519`.
3. Add a host alias to `~/.ssh/config.local` (untracked; included by the repo's `~/.ssh/config`):
   ```
   Host mini
     HostName 100.87.255.101      # mini's Tailscale IP (stable per tailnet). Find via: tailscale status
     User rv
   ```
4. Install your key on the mini once (enter the mini's login password when asked):
   ```sh
   ssh-copy-id mini
   ```

## Daily workflow

**On the mini** (once, or after a reboot) start sessions in tmux with `cc`:
```sh
tmux new -s proj     # a project session
cc                   # Claude Code on the API key
# Ctrl+b d to detach; the session keeps running
```
Repeat for other contexts, e.g. `tmux new -s light`.

**From the Air, on any network:**
```sh
mm mini                # mosh — snappy typing (or: ssh mini)
tmux attach -t proj    # same live session, continues where you left off
```
Use `tmux attach -d -t proj` to detach any other client (e.g. the mini's own screen) so the Air controls it alone and the terminal isn't resized to the smallest viewer.

**Leaving:** back out in two layers —
1. `Ctrl+b d` — detach tmux. The session keeps running on the mini; you drop to the mini's shell. (Do NOT type `exit` inside the session — that quits the program in the pane.)
2. `exit` (or `Ctrl+d`) — close the mosh/ssh connection, back to the Air.

Closing a terminal tab/pane only **detaches** a tmux session, it does not kill it — the session lives until `tmux kill-session -t <name>` or a reboot. Reattach anytime with `tmux attach -t <name>`.

## Keeping the mini reachable

The mini is the always-on host. Three things keep it reachable; one caveat.

- **Never sleep.** A sleeping Mac drops off the network. Set on the mini (admin password required):
  ```sh
  sudo pmset -c sleep 0        # never system-sleep on AC power
  sudo pmset -a autorestart 1  # auto-reboot after a power failure
  ```
  Verify with `pmset -g | grep -E 'sleep|autorestart'`. `displaysleep` and screen lock do not matter — SSH, Tailscale, and tmux all keep running while the screen is locked.
- **Stay logged in.** Tailscale's menu-bar app runs per-login, so leave the mini's user logged in. Logging out drops the tailnet connection.
- **Run work inside tmux** so it survives disconnects (see Daily workflow).
- **Caveat — FileVault + reboot.** FileVault is on (correct for a shared-office machine). After any reboot or power-loss restart, the mini stops at the pre-boot unlock screen with no networking — SSH and Tailscale cannot come up until the disk password is typed **physically on the mini**. So never reboot the mini remotely unless you can reach it in person.

## tmux socket note (macOS)

`zshrc` sets `export TMUX_TMPDIR="$HOME/.tmux"` so every login — the mini's GUI (Ghostty) and an incoming SSH login — shares one tmux server. Without it, macOS gives each login its own `$TMPDIR`, so a session started on the mini's screen is invisible when you `ssh` in (and vice versa). If you ever `ssh mini`, run `tmux ls`, and a session you know is running is missing, that is the symptom — confirm `TMUX_TMPDIR` is set in both logins.

Note: `tmux` only resolves over an **interactive** SSH login (`ssh mini`, then run tmux). A one-shot `ssh mini 'tmux ls'` runs non-interactively, skips `zshrc`, and reports `command not found` — expected, not a fault.

## Aliases and commands

| Command | What it does |
|---|---|
| `ssh mini` | Passwordless SSH to the mini over Tailscale (alias in `~/.ssh/config.local`). |
| `mm mini` | mosh to the mini — local echo hides relay latency. Helper in `~/.zshrc.local` (points mosh at the mini's absolute `mosh-server` path). |
| `cc` | `claude --dangerously-skip-permissions` on the API key. Everyday and project work. |
| `ccb` | Claude Code on the secondary key (`ANTHROPIC_API_KEY_B`); fallback when the primary is capped. |
| `awake` | `caffeinate -dimsu`; keep a Mac awake for a long run instead of the never-sleep setting. |
| `t <name>` | Attach to tmux session `<name>`, or create it. |
| `cstart` | Boot the three-pane tmux layout (session `cc`). |
| `tailscale status` | List tailnet devices and their `100.x` IPs. |
| `tailscale ping mini` | Test tailnet reachability to the mini. |

The `tailscale` command is an alias in `zshrc` pointing at the standalone app's in-bundle binary (`/Applications/Tailscale.app/Contents/MacOS/Tailscale`). A plain symlink out of the bundle crashes with a bundle-identifier error, so the alias runs it in place. Open a new shell after install for the alias to load.

## Connection checklist

Run top to bottom when `ssh mini` fails.

1. **Mini awake?** If it slept, wake it and confirm never-sleep is set. Symptom: `No route to host` or a hang.
2. **Tailscale up on both?** Menu-bar icon connected; `tailscale status` lists both `rishavs-mac-mini` and `rishavs-macbook-air`.
3. **Mini online?** `tailscale status | grep mini`. If offline, Tailscale is not running on the mini (it starts at login).
4. **Tailnet reachable?** `tailscale ping mini` returns `pong`. Relay via DERP is fine; `direct connection not established` is OK.
5. **SSH reachable?** `ssh -o BatchMode=yes mini true`.
   - `Permission denied (publickey...)` means connectivity is fine but the key is not installed: re-run `ssh-copy-id mini`.
   - A timeout or `No route to host` is a network, Tailscale, or sleep problem (steps 1-4), not auth.
6. **Right IP?** Tailscale IPs are stable, but if the mini was rebuilt, update `HostName` in `~/.ssh/config.local` from `tailscale status`.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `No route to host` on a local IP | Different WiFi or client isolation | Use `ssh mini` (Tailscale), not a local IP. |
| `ssh mini` hangs, then times out | Mini asleep or Tailscale down | Wake the mini and set never-sleep; check Tailscale on both. |
| `Permission denied (publickey...)` | Key not on the mini | `ssh-copy-id mini`. |
| Session gone after detach | Claude was run outside tmux, or the mini rebooted | Always run inside tmux; restart sessions after a reboot. |

## Source of truth

`~/Documents/projects/rv-dotfiles` is a clone of [rvs-23/rv-dotfiles](https://github.com/rvs-23/rv-dotfiles) and what the shell symlinks point to. Commit and push edits there; `git pull` on the other Mac.

## Notes

- **Personal tailnet.** Both Macs are on a personal Tailscale account (`23rishavsharma@`), not the Ontologize SSO tailnet. The tailnet holds only your own devices, you are the admin (no org ACL or SSO login loops), and traffic between devices is end-to-end encrypted. Tailscale does not route normal internet traffic and does not expose your local WiFi/LAN — there is no exit node or subnet route in use, so browsing speed is unaffected. The earlier company tailnet was dropped because its ACL/SSO blocked device-to-device SSH.
- **Remote Control is shelved.** It needs subscription auth (which conflicts with staying on the API key for limits) and the org has the admin toggle off. The old `ccrc` helper was removed (2026-09-16); if RC is ever enabled, re-add a `claude --remote-control` wrapper on the mini plus claude.ai/code on the Air for browser and phone access.
- **Off-network.** Tailscale works anywhere with internet, so this all works when the Air is away from WeWork.
- **Typing latency and mosh.** The Air↔mini link runs through a Tailscale DERP relay (`via DERP(blr)`, ~40–50ms), not a direct peer connection — WeWork's WiFi blocks the UDP hole-punching a direct link needs. Over plain `ssh` that means every keystroke round-trips and typing feels laggy. `mm mini` (mosh) echoes keystrokes locally and syncs in the background, so typing feels instant regardless. mosh is installed manually on both Macs (`brew install mosh`) and is deliberately **not** in the Brewfile; the `mm` helper lives in `~/.zshrc.local`, not the repo. If `mm mini` ever hangs after the SSH handshake, UDP is blocked — pin a port with `mosh -p 60001 --server=/opt/homebrew/bin/mosh-server mini`.
- **`mosh-server not found`.** Same PATH cause as tmux: mosh launches `mosh-server` over a non-interactive SSH that skips `zshrc`, so Homebrew's bin is absent. The `mm` helper works around it by passing `--server=/opt/homebrew/bin/mosh-server`.
- **Prompt host indicator.** `starship.toml` includes a `hostname` module with `ssh_only = true`, so a red hostname appears in the prompt only on remote sessions. Its presence = you are on the mini; absent = local. Keys off `SSH_CONNECTION` (set by both ssh and mosh).

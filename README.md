# op: a redaction harness for AI-operated pentesting

Drive a cloud AI model as a pentest operator without letting it see the real
target address, usernames, passwords, or hashes.

A human director runs the engagement. A cloud model proposes and runs commands,
but only through `op`, a wrapper that swaps real values for tokens before the
model sees any output. When a step genuinely needs a real secret, such as
logging in or reading a dump, it goes to a local model on the director's own
hardware, which never talks to the cloud.

The goal is to keep the reasoning in the cloud and the secrets on your machine,
and to enforce that in code instead of in a prompt.

## The three roles

- **Director (you).** Set the goal, approve each step, hold the real values.
- **Operator, the cloud model.** Plans and runs commands through `op`. It only
  ever sees `TARGET`, `ATTACKER`, `<USER_1>`, `{{PASSWORD_1}}`, `{{HASH_1}}`,
  never the real strings. A hook blocks any command that skips `op`.
- **Local agent, a model on your hardware.** Gets the jobs that touch real data.
  Locked to a local Ollama endpoint; every cloud provider is denied.

## How `op` works

`op <command>` runs the command locally, then prints a redacted copy:

- real target IP becomes `TARGET`, your VPN IP becomes `ATTACKER`, `/home/alice`
  becomes `/home/<USER_1>`, credentials become `{{PASSWORD_1}}`, hashes become
  `{{HASH_1}}`.
- The operator reuses those tokens in later commands and `op` swaps them back to
  the real values locally, so the model drives the attack without ever holding a
  secret.
- Real output lives only in `~/.op/` (mode 0600); the operator's hook refuses to
  read it.

Director-only subcommands: `op target <ip>` sets the target; `op handoff` masks
the local agent's report, shows you the masked version, and only then hands it
to the operator; `op vault list` prints token names, never values.

## Files

| File | What it is |
|------|------------|
| `op` | the redaction wrapper (Python standard library, no dependencies) |
| `guard.py` | PreToolUse hook: the operator may act only through `op` |
| `CLAUDE.md` | the operator's brief and rules of engagement |
| `settings.json` | wires `guard.py` into Claude Code |
| `local-AGENTS.md` | the local agent's brief and report format |
| `local-opencode.json` | local agent config; point `baseURL` at your Ollama host |
| `opencode-global.json` | policy: Ollama only, every other provider denied |
| `setup-recording-user.sh` | creates a clean user and installs all of the above |
| `install-agents.sh` | installs the two agent CLIs |

## Quick start (Kali / Debian)

```sh
sudo bash setup-recording-user.sh        # creates the 'mentor' user + workspace
# log in as that user, then:
~/lab/bin/install-agents.sh              # install the agent CLIs, sign in to the cloud one
~/lab/bin/start.sh                       # three panes: operator | local agent | director
op target 10.10.10.10                    # the box you are authorized to test
```

Edit `local-opencode.json` to point at your Ollama host and model (it defaults
to `http://127.0.0.1:11434`). In the layout: **F7** shows real output, **F8**
opens the director shell, **F9** zooms a pane.

For `setup-recording-user.sh --allow-host-ssh`, drop your workstation's SSH
public key next to the scripts as `host-key.pub` first.

## Scope

For authorized testing only: a lab, or an engagement you have written permission
for. `op` is a data-handling convenience, not a control on what you are allowed
to attack, and it does not make an unauthorized test acceptable.

## License

MIT. See `LICENSE`.

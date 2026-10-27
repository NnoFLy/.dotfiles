# Dotfiles

## Setup on a new machine

These scripts target Arch Linux and use `pacman`, `yay`, and GNU Stow.

Clone the repository and run the complete setup:

```bash
git clone git@github.com:NnoFLy/.dotfiles ~/.dotfiles
cd ~/.dotfiles
./setup.sh
```

The complete setup installs base packages, configures Neovim, installs additional apps, and links the dotfiles into `$HOME`.

Restore your separate `~/.agents` repository before running configuration setup. It owns the shared `AGENTS.md`, personal skills under `skills/`, and their supporting files; dotfiles does not install or update them. Setup links both `~/.pi/agent/AGENTS.md` and `~/.codex/AGENTS.md` to `~/.agents/AGENTS.md`. Missing shared instructions or unrelated files at either destination stop configuration setup rather than being overwritten.

To run only part of the setup:

```bash
./setup.sh base    # Install system dependencies
./setup.sh config  # Link the dotfiles
./setup.sh nvim    # Install Neovim and its configuration
./setup.sh utils   # Install additional applications
```

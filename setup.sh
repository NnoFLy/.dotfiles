#!/usr/bin/env bash

mkdir -p "$HOME/apps"

setup_config() {
    local dotfiles="${DOTFILES:-$HOME/.dotfiles}"

    command -v stow >/dev/null 2>&1 || {
        echo "stow is required; run '$0 base' first or install it manually" >&2
        return 1
    }

    if [[ ! -d "$dotfiles" ]]; then
        echo "Dotfiles directory not found: $dotfiles" >&2
        return 1
    fi

    dotfiles=$(cd -- "$dotfiles" && pwd -P) || return 1
    local instructions="$HOME/.agents/AGENTS.md" shared_resolved
    if [[ ! -f "$instructions" ]]; then
        echo "Shared instructions not found: $instructions; restore the separate ~/.agents repository first" >&2
        return 1
    fi

    shared_resolved=$(realpath -- "$instructions") || return 1
    local destination resolved
    for destination in "$HOME/.pi/agent/AGENTS.md" "$HOME/.codex/AGENTS.md"; do
        if [[ -e "$destination" || -L "$destination" ]]; then
            if [[ ! -L "$destination" ]]; then
                echo "Refusing to replace operator-owned instructions: $destination" >&2
                return 1
            fi
            resolved=$(realpath -m -- "$destination") || return 1
            if [[ "$resolved" != "$shared_resolved" &&
                  "$resolved" != "$dotfiles/pi/.pi/agent/AGENTS.md" &&
                  "$resolved" != "$dotfiles/codex/.codex/AGENTS.md" ]]; then
                echo "Refusing to replace an unrelated instruction link: $destination" >&2
                return 1
            fi
        fi
    done

    cd -- "$dotfiles" || return 1
    stow --no-folding --restow --target="$HOME" bashrc tmux pi codex || return 1
    mkdir -p -- "$HOME/.pi/agent" "$HOME/.codex" || return 1
    ln -sfn -- ../../.agents/AGENTS.md "$HOME/.pi/agent/AGENTS.md" || return 1
    ln -sfn -- ../.agents/AGENTS.md "$HOME/.codex/AGENTS.md"
}

install_emacs() {
    :
}

install_base() {
    sudo pacman -S --needed --noconfirm base-devel cmake ninja curl git 7zip bash-completion
    sudo pacman -S --needed --noconfirm \
        fzf \
        fd \
        ripgrep \
        zoxide \
        jq \
        go \
        uv \
        btop \
        cloc \
        docker \
        docker-compose \
        pass \
        stow \
        tmux \
        wl-clipboard \
        tree-sitter \
        tree-sitter-cli \
        gitu

    git clone https://aur.archlinux.org/yay.git ~/apps/yay/
    cd ~/apps/yay/
    makepkg -si
    cd -

    # Install `node-js/pnpm` https://nodejs.org/en/download/current
    # Download and install fnm:
    sudo pacman -S --needed --noconfirm fnm
    fnm install 26
    node -v # Should print "v26.7.0".
    npm install -g corepack
    corepack enable pnpm
    pnpm -v
}

setup_neovim() {
    git clone git@github.com:i0i-i0i/nvim.git ~/.config/nvim
    git clone https://github.com/neovim/neovim ~/apps/neovim/ --depth 1

    cd ~/apps/neovim/

    make CMAKE_BUILD_TYPE=Release -j$(( $(nproc) - 1))
    sudo make install

    cd -
}

install_apps() {
    yay -S --needed --noconfirm zen-browser-bin happ t3code-bin
}

case "${1:-}" in
    "config")
        setup_config
        ;;
    "base") echo 1
        install_base
        ;;
    "neovim" | "nvim")
        setup_neovim
        ;;
    "utils")
        install_apps
        ;;
    *)
        install_base
        setup_neovim
        install_apps
        setup_config
        ;;
esac


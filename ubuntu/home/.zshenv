# Ubuntu's /etc/zsh/zshrc runs compinit itself, before ~/.zshrc, unless this is
# set. That second compinit writes ~/.zcompdump at the top of $HOME (ubuntu/AGENTS.md,
# item 12) and costs startup time; oh-my-zsh runs compinit anyway. Only .zshenv
# loads early enough to set it. Every zsh reads this file, so keep it to this.
skip_global_compinit=1

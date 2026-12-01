# macOS: Apple's /etc/zshrc sources /etc/zshrc_Apple_Terminal before ~/.zshrc,
# and that saves Terminal.app's session state in ~/.zsh_sessions at the top of
# $HOME. iTerm doesn't use it. Only .zshenv loads early enough to stop it. Every
# zsh reads this file, so keep it to this.
SHELL_SESSIONS_DISABLE=1

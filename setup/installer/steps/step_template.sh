#!/usr/bin/env bash
set -e

source "$(dirname "$0")/helpers/logging_helper.sh"

step_name(){
  if [ "$1" = "-n" ] && [ -n "$2" ]; then
    echo "$2"
  fi
}

install() {
  echo "Install function not implemented"
  exit 1
}

is_installed_successfully() {
  echo "Post-installation Validate function not implemented"
  exit 1
}

execute_step() {
  run_safely source ~/.zshrc
  if ! is_installed_successfully; then
    log_warning "Not installed/setup already. Proceeding with installation."
    install

    run_safely source ~/.zshrc
    init_arm64_shell_environment # @todo: to be validated and cleaned
  else
    log_warning "Skipping redundant installation."
    return 0
  fi

  if ! is_installed_successfully; then
    log_error "Exiting: Error installing. Installation not proper."
    exit 1
  else
    log_success "Setup/Installation completed."
  fi
}
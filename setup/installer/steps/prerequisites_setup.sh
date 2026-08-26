#!/usr/bin/env bash
set -e

install_brew_arm() {
  run_safely which -a brew # log brew list
  if [ -x "/opt/homebrew/bin/brew" ]; then
    log_warning "Homebrew is already installed in ARM path"
  else
    echo "Installing Homebrew in ARM path"
    local output="$(/bin/bash -c "$(yes | curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh 2>&1)" 2>&1)"
    echo "$output"
    if [[ "$output" == *"Installation successful!"* && "$output" == *"Run brew help to get started"*  ]] ; then
      echo "Brew installed without errors"
    else
       if [[ "$output" == *"(mach-o file, but is an incompatible architecture (have 'x86_64', need 'arm64e'))"* ]] ; then
        echo "known error Matched"
        log_warning "Detected incompatible architecture for xcode."
        log_message "Cleaning & Reinstalling up x86_64 based Command Line Tools."
        # Add the commands to handle the error here
        run_as_sudo rm -rf /Library/Developer/CommandLineTools
        run_as_sudo xcode-select --install
        log_success "Reinstalled ARM based Command Line Tools."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
      else
        log_error "An unknown error occurred during Homebrew installation. Please install manually using: /bin/bash -c \"\$(yes | curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/instassll.sh)\""
        exit 1
      fi
    fi
  fi

  init_arm64_shell_environment
  log_success "Switched to ARM based brew."
  show_quick_tips "$BREW_QUICK_TIPS_MESSAGE"
}

setup_env() {
  export HOMEBREW_PREFIX="/opt/homebrew"
  export HOMEBREW_REPOSITORY="${HOMEBREW_PREFIX}"
  export HOMEBREW_NO_AUTO_UPDATE=1
}

setup_env
log_subtitle 'Homebrew for ARM'
install_brew_arm


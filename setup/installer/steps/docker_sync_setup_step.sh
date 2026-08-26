#!/usr/bin/env bash

is_installed_successfully() {
  run_safely fs-ruby3.3-env && docker-sync --version
}

install() {
  brew install rsync
  brew install fswatch
  brew install ruby@3.3
  fs-ruby3.3-env
  /opt/homebrew/opt/ruby@3.3/bin/gem install --user-install docker-sync
}

fs-ruby3.3-env() {
  export BREW_RUBY_PATH=$(brew --prefix ruby@3.3)
  export GEM_PATH="$GEM_HOME:$BREW_RUBY_PATH/lib/ruby/gems/3.3.0"
  export GEM_HOME="$HOME/.gem/ruby/3.3.0"
  export PATH="$GEM_HOME/bin:$BREW_RUBY_PATH/bin:$PATH"
  log_message "Using ruby version: $(ruby -v)"
}

clean_and_start_sync() {
  log_subtitle "Cleaning up and Starting docker sync."
  fs-ruby3.3-env
  /opt/homebrew/opt/ruby@3.3/bin/gem exec docker-sync clean -c setup/docker-sync.yml
  /opt/homebrew/opt/ruby@3.3/bin/gem exec docker-sync start -c setup/docker-sync.yml
#  docker-sync clean -c setup/docker-sync.yml
#  docker-sync start -c setup/docker-sync.yml
  log_message "Docker sync started in background."
}

run_safely source ~/.zshrc # For the shortcuts to reflect
log_subtitle "Setting up Ruby 3.3"
execute_step
chmod 700 ~/.ssh
chmod 600 ~/.ssh/*
clean_and_start_sync
show_quick_tips "$DOCKER_SYNC_QUICK_TIPS"

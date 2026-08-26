#!/usr/bin/env bash

is_installed_successfully() {
  podman exec -i rails_app_server bash -c ' rails runner "puts Account.find(1).id"' >> "$INSTALLATION_LOG_FILE" 2>&1
}

install() {
  if ! grep -E "^127\.0\.0\.1[[:space:]]+localhost\.freshservice-dev\.com$" /etc/hosts; then
    run_as_sudo bash -c 'echo "127.0.0.1 localhost.freshservice-dev.com" >> /etc/hosts'
  fi
  log_subtitle "Bootstrapping Dev DB"
  podman exec -i rails_app_server bash -c ' bundle install && RAILS_ASSET_BUILD=true RAILS_ENV=development  bundle exec rake db:bootstrap'
  podman restart rails_app_server
}

execute_step

setup_account_in_search_service() {
  log_message "Setting up account in search service"
  podman exec -i rails_app_server bash -c ' rails runner "Account.find(1).make_current; Search::CreateAliasSidekiq.new().perform({:sign_up => true})"'
}

bootstrap_test_db_parallely() {
  log_subtitle "Bootstrapping DB for RSpec in parallel terminal session"
  osascript -e 'tell application "Terminal" to do script "podman exec -i rails_app_server bash -c \"export RAILS_ENV=test && bundle install && RAILS_ASSET_BUILD=true bundle exec rake db:bootstrap\" "'
}

setup_account_in_search_service
bootstrap_test_db_parallely
show_troubleshooting_guide "$FRESHSERVICE_TROUBLESHOOTING_MESSAGE"
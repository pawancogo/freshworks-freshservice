#!/usr/bin/env bash

is_installed_successfully() {
  run_safely nvm use 22.14 && DEBUG=aws-azure-login aws-azure-login --help
}

install_brew_packages() {
  brew list awscli &>/dev/null || brew install awscli
  run_safely brew install chromium
  run_safely which chromium
}

install() {
  run_as_sudo rm -rf "$HOME/.nvm/versions/node/$(nvm current)/lib/node_modules/aws-azure-login"
  log_message 'Installing Dependencies'
  npm install -g aws-azure-login
  chmod +x "$HOME/.nvm/versions/node/$(nvm current)/bin/aws-azure-login"

  if ! echo "$PATH" | grep -q "$HOME/.nvm/versions/node/$(nvm current)/bin"; then
    echo 'export PATH="$PATH:$HOME/.nvm/versions/node/$(nvm current)/bin"' >> ~/.zshrc
    run_safely source ~/.zshrc
  fi
}

fetch_secrets() {
  # @todo: validate and try not to get credentials everytime
  if [ ! -f ~/.aws/config ]; then
    get_azure_username
#    sed -i '' "s/DUMMY_AZURE_USERNAME/${USER_AZURE_USERNAME}/g" setup/utility_files/aws_config
    mkdir -p ~/.aws
#    cp setup/utility_files/aws_config ~/.aws/config
    nvm use 22.14 && aws-azure-login --configure 2> >(tee -a "$INSTALLATION_LOG_FILE" >/dev/null) 1> >(tee /dev/tty | tee -a "$INSTALLATION_LOG_FILE" >/dev/null)
  fi

  nvm use 22.14 && DEBUG=aws-azure-login aws-azure-login --mode gui 2> >(tee -a "$INSTALLATION_LOG_FILE" >/dev/null) 1> >(tee /dev/tty | tee -a "$INSTALLATION_LOG_FILE" >/dev/null)
  if ! test -f ~/fw-secrets-util; then
    log_warning "Secret util does not exist."
    echo "Downloading from S3, Please wait .."
    aws s3 cp s3://fs-attachment-test/fwss/fw-secrets-util ~
    chmod +x ~/fw-secrets-util
  else
    log_warning "Secret util present already, skipping download."
  fi

  gem_contribsys_key=$(~/fw-secrets-util get secret freshservice/gem-contribsys-key --region=us-east-1 --tenant freshservice --environment=staging --assume-role arn:aws:iam::442227716440:role/fwss-secret-reader-freshservice)
  result=$(echo "$gem_contribsys_key" | sed -n 's/.*"gem-contribsys-key":"\([^"]*\)".*/\1/p')
  updated_gem_contribsys_key=$result

  aws s3 cp s3://fs-attachment-test/config/cert ./config/cert --recursive
  log_success "Secrets fetched"
}

log_subtitle "Azure login setup"
install_brew_packages
execute_step
log_subtitle "Fetching secrets from FWSS"
show_troubleshooting_guide "$CHROMIUM_TROUBLESHOOTING_MESSAGE"
fetch_secrets
#!/usr/bin/env bash

log_subtitle "NVM installation"

is_installed_successfully() {
  nvm > /dev/null 2>&1
}

install() {
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
}

execute_step

log_subtitle "Node installation"

is_installed_successfully() {
  run_safely nvm use $EXPECTED_NODE_VERSION
  # Find NVM correct node version path and load it into path to make sure 
  set_nvm_node_binary_path_to_front
  local node_version=$(node -v 2>&1)
  local command="${BASH_COMMAND}"
  if  [[ ! "${node_version}" =~ ${EXPECTED_PATTERN} ]]; then
    echo "FAILURE: Node.js version ${node_version} does NOT match the expected pattern v22.14.*"
    return 1 
  fi
  return 0
}

install() {
  nvm install $EXPECTED_NODE_VERSION && nvm use $EXPECTED_NODE_VERSION
}
execute_step
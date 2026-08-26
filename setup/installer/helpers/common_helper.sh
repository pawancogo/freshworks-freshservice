#!/usr/bin/env bash

safe_uninstall_brew_package() {
  local package_name="$1"
  if which "$package_name" > /dev/null; then
    echo "Uninstalling $package_name"
    brew uninstall --force "$package_name" || true
  else
    echo "$package_name is not installed, skipping uninstallation."
  fi
}

init_x86_64_shell() {
  eval "$(/usr/local/bin/brew shellenv)"
}

# Method: init_shell_environment
# Purpose: Initializes the current shell session with necessary environment variables
# Parameters: None
# Returns: 
#   0 - Success (shell environment initialized)
# Global Variables:
#   EXPECTED_NODE_VERSION - Used for Node.js binary path configuration
# Description: Sets up ARM64 Homebrew environment variables and ensures proper binary path 
#              precedence for tools used by the installation process
init_arm64_shell_environment() {
    eval "$(/opt/homebrew/bin/brew shellenv)"
    set_nvm_node_binary_path_to_front
}

# Method: add_package_binary_path_to_front
# Purpose: Adds a given directory path to the front of the PATH environment variable
# Parameters:
#   $1 (path_to_add) - The directory path to add to the beginning of PATH
# Returns:
#   0 - Success (path added or already at front)
#   1 - Failure (invalid directory path)
# Description: Validates the provided path exists, checks if it's already at the 
#              leftmost position in PATH, and adds it to the front if needed
add_package_binary_path_to_front() {
  local path_to_add="$1"
  
  # Validate the path exists
  if [[ -z "$path_to_add" || ! -d "$path_to_add" ]]; then
    echo "Invalid directory: $path_to_add"
    return 1
  fi

  # Check if the path is already at the leftmost position in PATH
  local current_first_path=$(echo "$PATH" | cut -d':' -f1)
  if [[ "$current_first_path" == "$path_to_add" ]]; then
    echo "Path $path_to_add is already at the leftmost position in PATH"
    return 0
  fi
  
  # Add the path to the beginning of PATH
  echo "Adding path $path_to_add to the front of PATH"
  run_safely export PATH="$path_to_add:$PATH"
  
  echo "Successfully added path to PATH"
  echo "Path: $path_to_add"
  return 0
}

# Method: set_nvm_node_binary_path_to_front
# Purpose: Prioritizes nvm-managed Node.js binary over brew-installed Node.js by adding it to the front of PATH
# Parameters: None (uses global EXPECTED_NODE_VERSION variable)
# Returns:
#   0 - Success or graceful skip (nvm not installed, version not found, etc.)
# Global Variables:
#   EXPECTED_NODE_VERSION - The Node.js version to use
# Description: Checks if nvm is installed, verifies the expected Node.js version
#              is available, gets the binary path, and adds it to the front of PATH
set_nvm_node_binary_path_to_front() {
  # Check if nvm is installed
  if ! command -v nvm &> /dev/null; then
    # NVM is not installed, skipping node path setup
    return 0
  fi
  
  # Check if the expected Node.js version is installed via nvm
  if ! nvm list | grep -q "$EXPECTED_NODE_VERSION"; then
    # Node.js version $EXPECTED_NODE_VERSION is not installed via nvm, skipping path setup
    return 0
  fi
  
  # Get the node path for the expected version
  local nvm_node_path
  if ! nvm_node_path=$(nvm which "$EXPECTED_NODE_VERSION" 2>/dev/null); then
    # Failed to get path for Node.js version $EXPECTED_NODE_VERSION
    return 0
  fi
  
  # Verify the node path exists
  if [[ ! -f "$nvm_node_path" ]]; then
    # Node.js binary not found at: $nvm_node_path
    return 0
  fi

  # Get the bin directory by removing the filename (safer approach)
  local bin_dir=$(dirname "$nvm_node_path")
  
  nvm_node_path="$nvm_node_path"
  echo "Setting Node.js path $nvm_node_path to version $EXPECTED_NODE_VERSION"
  add_package_binary_path_to_front "$bin_dir"
  
  return 0
}

run_as_sudo() {
  echo "Running command as sudo: $*"
  echo "$USER_SYSTEM_PASSWORD" | sudo -S "$@"
}

run_safely_as_sudo() {
  echo "Running command as sudo (safely): $*"
#  run_safely echo "$USER_SYSTEM_PASSWORD" | sudo -S "$@"
  echo "$USER_SYSTEM_PASSWORD" | sudo -S "$@" || echo "Command not successful."
  return 0;
}

install_brew_package() {
  echo "Installing brew package: $*"
  brew install "$@"
  init_arm64_shell_environment
}

run_safely() {
  local cmd="$*"
  echo "Running command safely: $cmd"
  "$@" || echo "Command not successful."
  return 0;
}

run_with_loading_state() {
  # use loading icon and do printf "\rWaiting for Search service process to be up (%ds)%s" "$i" "$(printf '.%.0s' {1..3})" > /dev/tty && sleep 10
  local message="$1"
  local command="$2"
  local finished_message="$3"
  local spin_chars=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
  echo "command: $command"
    until bash -c "$command"; do
#      printf "\r%s Waiting for %s process to be up..." "${spin_chars[i % ${#spin_chars[@]}]}" "$message" > >(tee /dev/tty >> "$INSTALLATION_LOG_FILE")
      i=0
      while [ $i -lt 100 ]; do
       printf "\r           %s %s %s" "${spin_chars[i % ${#spin_chars[@]}]}" "$message" > >(tee /dev/tty >> "$INSTALLATION_LOG_FILE")
       sleep 0.1
       i=$((i + 1))
      done
    done
    echo -e "\r           $finished_message                                 " | (tee /dev/tty >> "$INSTALLATION_LOG_FILE")
}

track_time() {
  local start_time=$(date +%s)
  local end_time
  local elapsed_time
  local elapsed_seconds
  local elapsed_minutes

  # Run the command
  "$@"

  # Get the end time
  end_time=$(date +%s)

  # Calculate the elapsed time
  elapsed_time=$((end_time - start_time))
  elapsed_seconds=$((elapsed_time % 60))
  elapsed_minutes=$((elapsed_time / 60))

  log_message "Step took $elapsed_minutes minutes, $elapsed_seconds seconds for installation."
}

enable_docker_compatibility() {
  export DOCKER_HOST="unix://$(podman machine inspect --format '{{.ConnectionInfo.PodmanSocket.Path}}')"
}

pull_ecr_image() {
  local image_name_with_tag=$1
  log_message "Pulling image $image_name_with_tag"
  podman pull --log-level=debug "$image_name_with_tag" >> "$INSTALLATION_LOG_FILE" 2>&1
}

# Parse curl response to extract HTTP code and body
parse_curl_response() {
    local response="$1"
    local -n http_code_ref=$2
    local -n response_body_ref=$3
    
    if [[ -n "$response" ]]; then
        # Get the last line as HTTP code
        http_code_ref=$(echo "$response" | tail -n1)
        
        # Validate that the last line is actually a numeric HTTP code
        if [[ "$http_code_ref" =~ ^[0-9]{3}$ ]]; then
            # Get everything except the last line as response body
            local line_count=$(echo "$response" | wc -l)
            if [[ $line_count -gt 1 ]]; then
                response_body_ref=$(echo "$response" | sed '$d')
            fi
        else
            # If last line isn't a valid HTTP code, treat entire response as body
            response_body_ref="$response"
            http_code_ref="000"
        fi
    else
        # Handle completely empty response
        http_code_ref="000"
        response_body_ref=""
    fi
}

# Generate a clean random ID (UUID without hyphens and in lowercase)
create_random_id() {
    local raw_uuid=$(uuidgen)
    local clean_uuid=$(echo "$raw_uuid" | tr -d '-' | tr '[:upper:]' '[:lower:]')
    echo "$clean_uuid"
}
#!/usr/bin/env bash

 set -e
 source "$(dirname "$0")/helpers/logging_helper.sh"
 source "$(dirname "$0")/helpers/constants.sh"
 source "$(dirname "$0")/helpers/common_helper.sh"
 source "$(dirname "$0")/helpers/metrics_tracker_helper.sh"

 validate_current_folder() {
  if [ "$(basename "$(pwd)")" != "itildesk" ]; then
    log_error "Error: Installer should be run from the itildesk directory."
    exit 1
  fi
 }

setup_shortcuts() {
  touch ~/.fs_setup_shortcuts
  sed "s|\"\$(pwd)\"|$(pwd)|g" setup/utility_files/fs_setup_shortcuts > ~/.fs_setup_shortcuts
  # @todo: registries.conf

  if (cat ~/.zshrc | grep  "^source ~/.fs_setup_shortcuts$"); then
    echo "fs_setup_shortcuts already being sourced in ~/.zshrc"
  else
    echo "source ~/.fs_setup_shortcuts" >> ~/.zshrc # setup dummy command and validate for avoiding redundant lines
  fi
  run_safely source ~/.zshrc
}

show_help_message() {
  echo -e "\n\033[1mAvailable commands:\033[0m\n"
  echo -e "  \033[1minstall\033[0m             - Installs the Freshservice application setup."
  echo -e "  \033[1mupdate\033[0m              - Updates MySQL container to latest version (backs up data, pulls new image, restarts service)."
  echo -e "  \033[1mstart\033[0m               - Starts all containers and Docker-sync. Useful after a system restart."
  echo -e "  \033[1mrestart-codesync\033[0m    - Restarts Docker-sync for syncing code from host to containers."
  echo -e "  \033[1mreboot\033[0m              - Restarts application containers (Ember, Rails, Sidekiq) without impacting data.
                        Useful for resolving bootsnap issues caused by deleted files not being removed from the container."
  echo -e "  \033[1mreset\033[0m               - Performs a full reset by cleaning data, removing containers, and reinitializing the setup."
  echo -e "  \033[1minstallation-logs\033[0m   - Displays logs related to the installation process."
  echo -e "  \033[1mcontainer-bash\033[0m      - Opens a bash shell in the specified container. Supported flags: rails, rails-test, ember.
                        Eg: fs-jarvis container-bash --rails"
  echo -e "  \033[1mlogs\033[0m                - Displays logs of all containers and Docker-sync together."
  echo -e "  \033[1mmetrics-info\033[0m        - Displays metrics tracking information (Machine ID, Repository name)."
  echo -e "  \033[1mversion\033[0m             - Displays the current version of the setup."
  echo -e "  \033[1mhelp\033[0m                - Displays this help message.\n"
}

execute_if_help_or_version() {
    # support --help and -h
    if [[ "$1" == "--help" || "$1" == "-h" ]]; then
      echo "Usage: fs-jarvis <command>"
      show_help_message
      exit 0
    fi

    # support --version and -v
    if [[ "$1" == "--version" || "$1" == "-v" ]]; then
      echo "Version: 1.0.0"
      exit 0
    fi
}

# Handle command completion and tracking
handle_command_completion() {
  local command_name="$1"
  local exit_code="$2"
  local start_time="$3"
  
  local end_time=$(date +%s)
  local duration=$((end_time - start_time))
  
  if [ $exit_code -ne 0 ]; then
    # Command failed - get last 100 lines from installation log for better context
    local log_context=""
    if [ -f "$INSTALLATION_LOG_FILE" ]; then
      log_context=$(tail -n 100 "$INSTALLATION_LOG_FILE" 2>/dev/null || echo "")
    fi
    
    # Command failed - track the failure
    track_command_run_failed "$command_name" "$log_context" "$duration"
    
    # Log the error and exit with the original exit code
    echo "Command '$command_name' failed with exit code $exit_code"
    exit $exit_code
  else
    # Command succeeded - track the success
    track_command_run "$command_name" "$duration"
  fi
}

execute_if_sub_commands() {
  # if $1 is empty, show help message

  if [ -z "$1" ]; then
    show_help_message
    exit 0
  fi
  # capture duration of command execution in seconds
  local start_time=$(date +%s)
  COMMAND_NAME="$1"
  local exit_code=0

  # Use existing FS_JARVIS_COMMAND_ID if set, otherwise generate a new one
  if [[ -z "$FS_JARVIS_COMMAND_ID" ]]; then
    export FS_JARVIS_COMMAND_ID="$(create_random_id)"
  fi

  # Initialize command tracking with unique command ID
  init_command_tracking "$COMMAND_NAME" "$FS_JARVIS_COMMAND_ID"

  execute_and_capture() {
    local cmd_output
    set +e
    if [[ "$1" == "source" ]]; then
      (
        export FS_JARVIS_COMMAND_ID="$FS_JARVIS_COMMAND_ID"
        source "$2"
        exit 0
      ) 2>/dev/null
    else
      (
        export FS_JARVIS_COMMAND_ID="$FS_JARVIS_COMMAND_ID"; 
        eval "$*"
      ) 2>/dev/null
    fi
    local command_exit_code=$?
    set -e
    if [ $command_exit_code -ne 0 ]; then
      exit_code=$command_exit_code
    else
      exit_code=0
    fi
  }


  case "$1" in
      install)
        execute_and_capture source "$(dirname "$0")/install.sh"
        ;;
      update)
        execute_and_capture source "$(dirname "$0")/update.sh"
        ;;
      reboot)
        execute_and_capture _fs_setup_reboot
        ;;
      reset)
        execute_and_capture _fs_setup_reset
        ;;
      start)
        execute_and_capture podman start $(podman ps -a -q) && _fs_docker_sync_restart
        ;;
      restart-codesync)
        execute_and_capture _fs_docker_sync_restart
        ;;
      logs)
        execute_and_capture _fs_setup_logs
        ;;
      installation-logs)
        execute_and_capture tail -f "$INSTALLATION_LOG_FILE"
        ;;
      metrics-info)
        local machine_id=$(get_machine_id)
        local repo_name=$(get_repo_name)
        echo "Machine ID: $machine_id"
        echo "REPO_NAME: $repo_name"
        ;;
      container-bash)

        if [ -z "$2" ]; then
          echo "Usage: fs-jarvis container-bash --<container-flag>. Supported flags: rails, rails-test, ember"
          exit 1
        fi
        case "$2" in
          "--rails")
            execute_and_capture _fs_rails
            ;;
          "--rails-test")
            execute_and_capture _fs_rails_test
            ;;
          "--ember")
            execute_and_capture _fs_ember
            ;;
          *)
            echo "Invalid container flag. Supported flags: rails, rails-test, ember"
            exit 1
            ;;
        esac
        ;;
      *)
        echo "$1"
        echo "Invalid command. Available commands: install, update, start, restart-codesync, reboot, reset, installation-logs, logs, metrics-info, version, help."
        exit 1
        ;;
    esac 2>&1

  # Handle command completion and tracking
  handle_command_completion "$COMMAND_NAME" "$exit_code" "$start_time"
}


execute() {
  mkdir -p "$(dirname "$INSTALLATION_LOG_FILE")"
  touch "$INSTALLATION_LOG_FILE"
  
  # Initialize metrics tracking
  init_metrics_tracking
  
  validate_current_folder
  setup_shortcuts >> "$INSTALLATION_LOG_FILE" 2>&1
  execute_if_help_or_version "$1"
  execute_if_sub_commands "$1" "$2"
}

execute "$1" "$2"
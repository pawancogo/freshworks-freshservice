#!/usr/bin/env bash
set -e

source "$(dirname "$0")/helpers/get_user_inputs.sh"
source "$(dirname "$0")/helpers/logging_helper.sh"
source "$(dirname "$0")/helpers/common_helper.sh"
source "$(dirname "$0")/helpers/metrics_tracker_helper.sh"
source "$(dirname "$0")/steps/step_template.sh"

trap 'handle_script_exits' EXIT

handle_script_exits() {
  # do nothing if exit code is 0.
  if [ $? -eq 0 ]; then
    return
  fi

  echo "Script exited unexpectedly."
  if [ -f "$PATCH_FILE" ]; then
    echo "Trying to revert git patch"
    run_safely "$(git apply --reverse "$PATCH_FILE" > /dev/null)"
  fi

  LAST_ERROR_CODE=$?
  local command="${BASH_COMMAND}"
  local caller_info=$(caller 0)
  local line_number=$(echo "$caller_info" | awk '{print $1}')
  local source_file=$(echo "$caller_info" | awk '{print $3}')

  notify_script_halted

  # Also log to installation log
  echo -e "\n\n\n" > /dev/tty
  show_recent_error_logs

  # If using macOS, show notification
  if command -v osascript &> /dev/null; then
    osascript -e "display alert \"Setup Error\" message \"Error in $source_file at line $line_number. Exit code: $LAST_ERROR_CODE\""
  fi

  return $LAST_ERROR_CODE
}

show_recent_error_logs() {
  log_error "Error in $source_file."
  log_message "Caller info: $caller_info"
  log_error "Command: $command"
  echo -e "\n\n" > /dev/tty
  echo -e "\033[0;31mLast few lines of error in verbose logs. For complete logs, check $INSTALLATION_LOG_FILE\033[0m" > /dev/tty
  echo -e "\033[0;31m$(printf -- '-%.0s' {1..130})\033[0m" > /dev/tty
  if grep -q "Starting new script execution session." "$INSTALLATION_LOG_FILE"; then
    last_starting_line=$(grep -n "Starting new script execution session." "$INSTALLATION_LOG_FILE" | tail -n 1 | cut -d: -f1)
    if grep -q "Executing step" "$INSTALLATION_LOG_FILE"; then
      last_executing_line=$(grep -n "Executing step" "$INSTALLATION_LOG_FILE" | tail -n 1 | cut -d: -f1)
    fi
    tail -n +"$((last_starting_line + 1))" "$INSTALLATION_LOG_FILE" | sed '/Script exited unexpectedly/,$d' | tail -n 15 > /dev/tty
  fi
}

apply_setup_git_patch() {
#  git reset --hard
#  git apply "$PATCH_FILE"
  git apply "$PATCH_FILE" || log_warning "Local patches for setup cannot be applied. Please ensure the '$PATCH_FILE' file is applied manually to prevent potential issues in specific application pages after setup."
}


execute_installation_steps() {
  local total_steps=${#STEP_SCRIPTS[@]}

  # Generate installation flow ID inline and store it in a variable
  local installation_flow_id=$(create_random_id)

  for ((step_no=0; step_no<${total_steps}; step_no++)); do
    local title="${STEP_TITLES[$step_no]}"
    local script="${STEP_SCRIPTS[$step_no]}"
    # capture all failures and track installation step failed
    if [[ -z "$title" || -z "$script" ]]; then
      log_error "Step title or script is empty for step number $((step_no + 1)). Please check the STEP_TITLES and STEP_SCRIPTS arrays."
      track_installation_step_failed "Step $((step_no + 1))" "Step title or script is empty" 0 "$installation_flow_id"
      continue
    fi
    # track duration in seconds for each step
    local start_time=$(date +%s)  
    log_title "STEP[$((step_no + 1))/${total_steps}]: ${title}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Executing step: $title with file $script"
    export CURRENT_STEP="$title"
    
    # Execute step with error handling
    local step_exit_code=0
    local error_message=""
    
    # Capture the command output and exit code properly
    set +e
    error_message=$(track_time source "$(dirname "$0")/steps/${script}" 2>&1)
    step_exit_code=$?
    set -e

    if [ $step_exit_code -ne 0 ]; then
      local end_time=$(date +%s)
      local duration=$((end_time - start_time))
      
      # Track installation step failed
      track_installation_step_failed "$title" "$error_message" "$duration" "$installation_flow_id"
      
      echo "[$(date '+%Y-%m-%d %H:%M:%S')] Failed step: $title"
      exit $step_exit_code
    fi
    
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Finished step: $title"
    #track installation step completed
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))
    # use this method track_installation_step_completed instead of track_step_completed
    track_installation_step_completed "$title" "$duration" "$installation_flow_id"
  done
}

validate_arm64() {
  echo "Executing step: Validating ARM64 architecture"
  if [ "$(uname -m)" != "arm64" ]; then
    clog_new_line
    log_error "This script must be run on an ARM64 machine. Ensure \`uname -m\` returns \`arm64\`.
        If you are on an ARM64 machine, use a terminal without Rosetta enabled.
        Also, ensure x86_64 brew is not enabled by default (e.g., in .zprofile)."
    clog_new_line
    log_message "\033[0;32mRecommended: Use the terminal in editors like RubyMine or VS Code, which are likely ARM64-compatible.\033[0m"
    exit 1
  fi
}

show_warnings() {
  local message="Prerequisites:
  • Access to Freshdesk GitHub org is required
      for search service setup.
  • Access to freshservice-staging AWS account
      is needed for aws-azure-login.

  Impacts:
  • Existing podman installation will be cleaned
     and reinstalled.
  • Docker, Docker-compose will be removed
     favouring podman.

  • Ensure the project folder is clean of
    uncommitted/unstaged git changes;
  "

    # Show warning dialog
    osascript <<EOF
      tell application "System Events"
        activate
        display dialog "$message" with title "Freshservice Installer: Warning" buttons {"Cancel", "Continue"} default button "Continue" with icon caution
        set user_choice to button returned of result
        if user_choice is "Cancel" then
          error "Installation cancelled by user"
        end if
      end tell
EOF
}

show_verbose_logging_message() {
  clog_new_line
  echo -e "Installation progress is logged at \033[1;34m$INSTALLATION_LOG_FILE\033[0;30m. Use \033[1;34m\`fs-jarvis installation-logs\`\033[0;30m or check the file for details." | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
  }

setup() {
  echo "Starting new script execution session."
  echo "===== [$(date '+%Y-%m-%d %H:%M:%S')] Starting FRESHSERVICE APPLICATION SETUP ====="
  
  # Initialize metrics tracking
  init_metrics_tracking
  
  validate_arm64
  show_verbose_logging_message
  show_warnings
  apply_setup_git_patch
  prompt_and_set_system_password
  execute_installation_steps
  log_message "Closing script execution"
  log_success "Finished: Installation completed successfully."
  line=$(grep '^Your test account is ready and you can set password and activate the same using this' "$INSTALLATION_LOG_FILE" | tail -n 1)
  log_message "$line"
}

mkdir -p "$(dirname "$INSTALLATION_LOG_FILE")"
touch "$INSTALLATION_LOG_FILE"
exec 1>> "$INSTALLATION_LOG_FILE" 2>&1
setup
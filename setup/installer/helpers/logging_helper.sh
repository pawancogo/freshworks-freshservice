#!/usr/bin/env bash

log_title() {
  clog_new_line | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
  local name=$1
  echo -e "\033[1;32m${name}\033[0m"  | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

clog_new_line() {
  echo -e "  " > /dev/tty
}

adddate() {
    while IFS= read -r line; do
        printf '%s %s\n' "$(date)" "$line";
    done
}

log_subtitle() {
  echo -e "\033[1;34m      ${1}\033[0m"  | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_message() {
 echo -e "           ${1}" | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_error() {
  # red color
  echo -e "\033[1;31m        ${1}\033[0m"  | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_warning() {
  # yellow color
  echo -e "\033[1;33m        ${1}\033[0m" | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_warning_with_icon() {
  # yellow color
  echo -e "\033[1;33m       ⚠️  ${1}\033[0m" | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_success() {
  # green color
  echo -e "\033[1;32m        ${1}\033[0m" | tee /dev/tty >> "$INSTALLATION_LOG_FILE"
}

log_overwrite_with_progress_showing() {
  # overwrite the last line
  echo -e "\033[1A\033[K${1}"
}

run_with_console_logging() {
  "$@" 2>&1
}


setup_installation_log_file() {
#  echo "Setting up log file"
  mkdir -p setup/logs
  # rename file if already exists
  # @todo: Add to gitignore
  if [ -f "$INSTALLATION_LOG_FILE" ]; then
    mv "$INSTALLATION_LOG_FILE" "$INSTALLATION_LOG_FILE.backup.$(date +"%Y-%m-%d-%H-%M-%S")"
    touch "$INSTALLATION_LOG_FILE"
  fi
}

setup_log_files() {
  rm -f "$CONSOLE_LOGGING_FILE"
  mkdir -p setup/logs
  touch "$CONSOLE_LOGGING_FILE"
  setup_installation_log_file
}

# Define the function to conditionally process the output
conditional_log() {
    local log_file="$1"

    # Read each line of input
    while IFS= read -r line; do
        # Check if the line starts with [clog]
        if [[ "$line" == "[clog]"* ]]; then
            # Remove the [clog] prefix and send to console
            echo "${line#"[clog] "}" >&1
            echo "${line#"[clog] "}" >> "$log_file"
        else
            # Write to the log file
            echo "$line" >> "$log_file"
        fi
    done
}

notify_script_halted() {
  osascript -e 'display notification "Error: Script execution halted" with title "Freshservice Installer"'
}

notify_script_completed() {
  osascript -e 'display notification "Installation done successfully" with title "Freshservice Installer: Completed"'
}

print_text_in_box() {
  # Fetch the last few lines
  last_lines="$1"
  if [[ -z "$last_lines" ]]; then
    echo "No lines to display from the log file." > /dev/tty
    exit 0
  fi

  # Strip color codes and calculate the maximum line length
  max_length=$(echo "$last_lines" | sed -r 's/\x1B\[[0-9;]*[mK]//g' | awk '{ if (length > max) max = length } END { print max }')
  if [[ -z "$max_length" ]]; then
    echo "Error: Unable to calculate max line length." > /dev/tty
    exit 1
  fi

  # Add padding for the box
  box_width=$((max_length + 4))
#  echo "Box width: $box_width" > /dev/tty

  # Display the lines in a dynamically sized box
echo "$last_lines" | sed -r 's/\x1B\[[0-9;]*[mK]//g' | awk -v width="$box_width" '
BEGIN {
    line = ""  # Add 8 spaces
    for (i = 0; i < width; i++) line = line "─"
    printf "             ┌%s┐\n", line
}
{
    printf "             │ %-" width-2 "s │\n", $0
}
END {
    line = ""  # Add 8 spaces
    for (i = 0; i < width; i++) line = line "─"
    printf "             └%s┘\n", line
}' > /dev/tty
#  echo -e "Printed to console method" > /dev/tty
}

show_quick_tips() {
  # Styled Quick Tips title
  clog_new_line
#  echo -e "\033[1;36m             💡💡 Quick Tips 💡💡\033[0m" > /dev/tty
  echo -e "\033[1;35m             💡💡 Quick Tips 💡💡\033[0m" > /dev/tty
  print_text_in_box "$1"
  clog_new_line
}

show_troubleshooting_guide() {
  # Styled Troubleshooting title with red color
  clog_new_line
  echo -e "\033[1;31m             ⚠️  Troubleshooting Guide ⚠️\033[0m" > /dev/tty
  print_text_in_box "$1"
  clog_new_line
}
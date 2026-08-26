#!/usr/bin/env bash

# Global variables for metrics tracking
MACHINE_ID_FILE="${MACHINE_ID_FILE:-setup/logs/machine_id.txt}"
COMMAND_ID_FILE="${COMMAND_ID_FILE:-setup/logs/command_id.txt}"
MACHINE_ID=""
REPO_NAME=""

# Source Haystack sender - use absolute path relative to this script's location
source "$(dirname "${BASH_SOURCE[0]}")/haystack_sender.sh"


# Get machine ID from file
get_machine_id() {
    if [[ -f "$MACHINE_ID_FILE" ]]; then
        cat "$MACHINE_ID_FILE"
    else
        echo ""
    fi
}

# Initialize metrics tracking system
init_metrics_tracking() {
    mkdir -p setup/logs    
    # Create or get machine ID
    create_machine_id
    MACHINE_ID=$(get_machine_id)
    
    # Get repository name
    REPO_NAME=$(get_repo_name)
}

# Create a GUID in a file if that file does not exist
# Will happen only once for a machine unless the file is deleted
create_machine_id() {
    local machine_id_file="${1:-$MACHINE_ID_FILE}"
    
    if [[ ! -f "$machine_id_file" ]]; then
        mkdir -p "$(dirname "$machine_id_file")"
        # Generate UUID and remove special characters (hyphens) to support haystack log search better
        local clean_uuid=$(create_random_id)
        echo "$clean_uuid" > "$machine_id_file"
        
        # Make the file read-only to prevent accidental deletion/modification
        chflags uchg "$machine_id_file"
    fi
}

# Get repository name from git or directory
get_repo_name() {
    local repo_name=""
    
    # Try to get from git remote
    if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
        repo_name=$(git remote get-url origin 2>/dev/null | sed 's/.*\///' | sed 's/\.git$//' || echo "")
    fi
    
    # Fallback to directory name
    if [[ -z "$repo_name" ]]; then
        repo_name=$(basename "$(pwd)")
    fi
    
    echo "$repo_name"
}

# Get current timestamp in UTC
get_event_timestamp() {
    date -u '+%Y-%m-%dT%H:%M:%S.%3NZ'
}

# Initialize command tracking system
init_command_tracking() {
    local command_name="$1"
    local provided_command_id="$2"
    
    # Save command ID to file for future sessions
    mkdir -p "$(dirname "$COMMAND_ID_FILE")"
    echo "$provided_command_id" > "$COMMAND_ID_FILE"    
}

# Main tracking method - wrapper.track equivalent
track() {
    local event_name="$1"
    shift # Remove the first argument (event_name) so $@ contains only properties
    
    local timestamp=$(get_event_timestamp)
    
    # Build event properties JSON - always include machine_id, repo_name, and command_id as properties
    local properties_json="\"machine_id\": \"$MACHINE_ID\", \"repo_name\": \"$REPO_NAME\""
    
    # Read command_id from file if available
    local command_id=""
    if [[ -f "$COMMAND_ID_FILE" ]]; then
        command_id=$(cat "$COMMAND_ID_FILE")
    fi
    
    if [[ -n "$command_id" ]]; then
        properties_json="$properties_json, \"command_id\": \"$command_id\""
    fi
    
    # Add additional properties passed as arguments
    for prop in "$@"; do
        if [[ -n "$prop" ]]; then
            properties_json="$properties_json, $prop"
        fi
    done
    
    # Create event JSON object
    local event_json=$(cat <<EOF
{
  "event_type": "$event_name",
  "timestamp": "$timestamp",
  "properties": { $properties_json }
}
EOF
)

    # Send to Haystack
    send_metrics_to_haystack "$event_json"
}


# 1. Tool Installation Completed
# Trigger: Fired after the entire Fs-jarvis CLI tool installation process is successfully completed
track_tool_installation_completed() {
    track "tool_installation_completed"
}

# 2. Installation Step Completed
# Trigger: Fired immediately after a distinct step within the Fs-jarvis setup installation process successfully finishes
track_installation_step_completed() {
    local step_name="$1"
    local duration="${2:-0}"
    local installation_id="$3"
    
    if [[ -z "$step_name" ]]; then
        echo "Step name is required for track_installation_step_completed"
        return 1
    fi
    
    local properties=()
    properties+=("\"step_name\": \"$step_name\"")
    properties+=("\"duration_seconds\": $duration")
    
    if [[ -n "$installation_id" ]]; then
        properties+=("\"installation_id\": \"$installation_id\"")
    fi
    
    # Pass the event name and all properties as arguments
    track "installation_step_completed" "${properties[@]}"
}

# 3. Installation Step Failed
# Trigger: Fired when a specific step during the Fs-jarvis setup installation process encounters an error and fails to complete successfully
track_installation_step_failed() {
    local step_name="$1"
    local exception_details="$2"
    local duration="${3:-0}"
    local installation_id="$4"
    
    if [[ -z "$step_name" ]]; then
        echo "Step name is required for track_installation_step_failed"
        return 1
    fi
    
    # Sanitize exception details - remove sensitive information
    local sanitized_exception=$(sanitize_exception_details "$exception_details")
    
    local properties=()
    properties+=("\"step_name\": \"$step_name\"")
    properties+=("\"exception_details\": \"$sanitized_exception\"")
    properties+=("\"duration_seconds\": $duration")
    
    if [[ -n "$installation_id" ]]; then
        properties+=("\"installation_id\": \"$installation_id\"")
    fi
    
    # Pass the event name and all properties as arguments
    track "installation_step_failed" "${properties[@]}"
}

# 4. Command Run
# Trigger: Fired immediately before or after a Fs-jarvis command is executed by the user
track_command_run() {
    local command_name="$1"
    local duration="${2:-0}"
    
    if [[ -z "$command_name" ]]; then
        echo "Command name is required for track_command_run"
        return 1
    fi
    
    local properties=()
    properties+=("\"command_name\": \"$command_name\"")
    properties+=("\"duration_seconds\": $duration")
    
    # Pass the event name and all properties as arguments
    track "command_run" "${properties[@]}"
}

# 5. Command Run Failed
# Trigger: Fired when a Fs-jarvis command fails to execute successfully
track_command_run_failed() {
    local command_name="$1"
    local exception_details="$2"
    local duration="${3:-0}"
    
    if [[ -z "$command_name" ]]; then
        echo "Command name is required for track_command_run_failed"
        return 1
    fi
    
    # Sanitize exception details - remove sensitive information
    local sanitized_exception=$(sanitize_exception_details "$exception_details")
    
    local properties=()
    properties+=("\"command_name\": \"$command_name\"")
    properties+=("\"exception_details\": \"$sanitized_exception\"")
    properties+=("\"duration_seconds\": $duration")
    
    # Pass the event name and all properties as arguments
    track "command_run_failed" "${properties[@]}"
}

# ===========================================
# HELPER FUNCTIONS
# ===========================================

# Sanitize exception details to remove sensitive information
sanitize_exception_details() {
    local exception="$1"
    
    # Remove potential sensitive information
    # Remove file paths that might contain usernames
    exception=$(echo "$exception" | sed 's|/Users/[^/]*/|/Users/****/|g')
    exception=$(echo "$exception" | sed 's|/home/[^/]*/|/home/****/|g')
    
    # Remove potential passwords or tokens (common patterns)
    exception=$(echo "$exception" | sed 's/password[[:space:]]*=[[:space:]]*[^[:space:]]*/password=***/gi')
    exception=$(echo "$exception" | sed 's/token[[:space:]]*=[[:space:]]*[^[:space:]]*/token=***/gi')
    exception=$(echo "$exception" | sed 's/key[[:space:]]*=[[:space:]]*[^[:space:]]*/key=***/gi')
    
    # Make it JSON-safe by escaping special characters
    # Escape backslashes first (must be first)
    exception=$(echo "$exception" | sed 's/\\/\\\\/g')
    # Escape double quotes
    exception=$(echo "$exception" | sed 's/"/\\"/g')
    # Escape newlines using tr instead of sed to avoid label issues
    exception=$(echo "$exception" | tr '\n' ' ')
    # Escape carriage returns
    exception=$(echo "$exception" | sed 's/\r/\\r/g')
    # Escape tabs
    exception=$(echo "$exception" | sed 's/\t/\\t/g')
    # Escape form feeds
    exception=$(echo "$exception" | sed 's/\f/\\f/g')
    # Escape backspace
    exception=$(echo "$exception" | sed 's/\b/\\b/g')
    
    # Remove control characters that might break JSON
    exception=$(echo "$exception" | tr -d '\000-\037\177')
    
    # Remove ANSI color codes and escape sequences
    exception=$(echo "$exception" | sed 's/\x1b\[[0-9;]*m//g')
    exception=$(echo "$exception" | sed 's/\x1b\[[0-9;]*[A-Za-z]//g')
    
    # Truncate if too long (keep last 1000 characters for context)
    if [[ ${#exception} -gt 1000 ]]; then
        exception="...${exception: -1000}"
    fi
    
    echo "$exception"
}
#!/usr/bin/env bash

# Cache for environment metadata (moved here from global scope)
_CACHED_ENV_META=""
_ENV_META_CACHE_FILE="$(pwd)/setup/logs/env_meta_cache.json"

# Get environment metadata
get_environment_meta() {
    # Return cached result if available in memory
    if [[ -n "$_CACHED_ENV_META" ]]; then
        echo "$_CACHED_ENV_META"
        return
    fi
    
    # Try to load from cache file if it exists and is recent (less than 24 hours old)
    if [[ -f "$_ENV_META_CACHE_FILE" ]]; then
        local cache_age=$(($(date +%s) - $(stat -f %m "$_ENV_META_CACHE_FILE" 2>/dev/null || echo 0)))
        if [[ $cache_age -lt 86400 ]]; then  # 24 hours = 86400 seconds
            _CACHED_ENV_META=$(cat "$_ENV_META_CACHE_FILE")
            echo "$_CACHED_ENV_META"
            return
        fi
    fi
    
    local os_name=$(uname -s)
    local os_version=$(uname -r)
    local hardware_concurrency=$(sysctl -n hw.ncpu 2>/dev/null || echo "1")
    
    _CACHED_ENV_META=$(cat <<EOF
{
    "ua_os": "$os_name",
    "ua_ov": "$os_version",
    "u_dc": $hardware_concurrency
}
EOF
)
    
    # Save to cache file for future sessions
    mkdir -p "$(dirname "$_ENV_META_CACHE_FILE")"
    echo "$_CACHED_ENV_META" > "$_ENV_META_CACHE_FILE"
    
    echo "$_CACHED_ENV_META"
}

# Convert metrics event to Haystack log event format
convert_to_haystack_format() {
    local event_json="$1"
    
    # Extract fields from the metrics event JSON
    local event_type=$(echo "$event_json" | grep -o '"event_type": "[^"]*"' | cut -d'"' -f4)
    local timestamp=$(echo "$event_json" | grep -o '"timestamp": "[^"]*"' | cut -d'"' -f4)
    
    # Convert timestamp to UNIX_MS format
    local unix_timestamp
    if command -v date >/dev/null 2>&1; then
        unix_timestamp=$(date -j -f "%Y-%m-%dT%H:%M:%S.%NZ" "$timestamp" "+%s000" 2>/dev/null || echo "$(date +%s)000")
    else
        unix_timestamp="$(date +%s)000"
    fi
    
    # Create log message
    local log_message="[$event_type] Installation metrics event"
    
    # Dynamically extract all properties and add c_ prefix
    local custom_fields=""
    if echo "$event_json" | grep -q '"properties"'; then
        # Extract the properties object content
        local properties_content=$(echo "$event_json" | sed -n 's/.*"properties":[[:space:]]*{\([^}]*\)}.*/\1/p')
        
        if [[ -n "$properties_content" ]]; then
            # Split by comma and process each field
            local field_parts=()
            while IFS=',' read -ra PARTS; do
                for part in "${PARTS[@]}"; do
                    # Clean up whitespace
                    part=$(echo "$part" | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')
                    
                    if [[ -n "$part" ]]; then
                        # Extract field name and value
                        if [[ "$part" =~ \"([^\"]+)\":[[:space:]]*(.+) ]]; then
                            local field_name="${BASH_REMATCH[1]}"
                            local field_value="${BASH_REMATCH[2]}"
                            
                            # Add c_ prefix to field name and create the field
                            field_parts+=("\"c_${field_name}\": ${field_value}")
                        fi
                    fi
                done
            done <<< "$properties_content"
            
            # Join all fields with commas
            if [[ ${#field_parts[@]} -gt 0 ]]; then
                local IFS=', '
                custom_fields=", ${field_parts[*]}"
            fi
        fi
    fi
    
    # Build the Haystack event object
    cat <<EOF
{
    "e_ts": $unix_timestamp,
    "msg": "$log_message",
    "c_event_type": "$event_type",
    "c_source": "fs-jarvis-installer"$custom_fields
}
EOF
}

# Send event to Haystack
send_to_haystack() {
    local event_json="$1"

    # Create logs directory if it doesn't exist
    mkdir -p "$(pwd)/setup/logs"
    
    # Define log file for haystack operations
    local haystack_log_file="$(pwd)/setup/logs/haystack.log"
    
    # Skip if auth token is not set
    if [[ -z "$HAYSTACK_AUTH_TOKEN" ]]; then
        echo "Haystack auth token not set. Skipping haystack logging." >> "$haystack_log_file"
        return 0
    fi
    
    # Decode base64 auth token
    local decoded_token
    if command -v base64 >/dev/null 2>&1; then
        decoded_token=$(echo "$HAYSTACK_AUTH_TOKEN" | base64 -d 2>/dev/null || echo "$HAYSTACK_AUTH_TOKEN")
    else
        decoded_token="$HAYSTACK_AUTH_TOKEN"
    fi
    
    local endpoint=$HAYSTACK_STAGING_URL
    local meta=$(get_environment_meta)
    local haystack_event=$(convert_to_haystack_format "$event_json")
    
    # Create payload
    local payload=$(cat <<EOF
{
    "meta": $meta,
    "events": [$haystack_event]
}
EOF
)
    
    # Send to Haystack with timeout and error handling
    local response
    local exit_code=0
    echo "Sending event to Haystack: $payload" >> "$(pwd)/setup/logs/metrics-2.json"
    response=$(curl -s -w "\n%{http_code}" \
        -X POST \
        -H "Content-Type: application/json" \
        -H "x-auth-token: $decoded_token" \
        -d "$payload" \
        --max-time 5 \
        --retry 2 \
        --retry-delay 1 \
        "$endpoint" 2>>"$haystack_log_file") || exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        echo "Failed to send event to Haystack: curl failed with exit code $exit_code" >> "$haystack_log_file"
        return 1
    fi
    
    # Parse curl response
    local http_code=""
    local response_body=""
    parse_curl_response "$response" http_code response_body
    
    # Validate HTTP code is numeric
    if [[ ! "$http_code" =~ ^[0-9]+$ ]]; then
        echo "Failed to send event to Haystack: Invalid HTTP response" >> "$haystack_log_file"
        return 1
    fi
    
    if [[ "$http_code" -ge 200 && "$http_code" -lt 300 ]]; then
        echo "Successfully sent event to Haystack" >> "$haystack_log_file"
    else
        echo "Failed to send event to Haystack: HTTP $http_code - $response_body" >> "$haystack_log_file"
        return 1
    fi
}

# Main function to be called from metrics_tracker_helper.sh
send_metrics_to_haystack() {
    local event_json="$1"
    
    # Send to Haystack in background to avoid blocking, redirect all output to log file
    (send_to_haystack "$event_json" &) >> "$(pwd)/setup/logs/haystack.log" 2>&1
}

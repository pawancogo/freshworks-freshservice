#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

BACKUP_DIR="$PROJECT_ROOT/setup/tmp"
BACKUP_FILE="$BACKUP_DIR/mysql_db_backup.sql"
MYSQL_CONTAINER="mysql_server"
MYSQL_IMAGE="442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/mysql:8.4.5"
DATABASE_NAME="itildesk1"
ECR_REGISTRY="442227716440.dkr.ecr.us-east-1.amazonaws.com"
ECR_REGION="us-east-1"
FS_JARVIS_STATE_FILE="${FS_JARVIS_STATE_FILE:-setup/store/state.sh}"

init_environment() {
  mkdir -p "$PROJECT_ROOT/setup/logs"
  mkdir -p "$PROJECT_ROOT/setup/tmp"
  mkdir -p "$PROJECT_ROOT/setup/store"

  cd "$PROJECT_ROOT" || {
    echo "Error: Failed to change to project root: $PROJECT_ROOT" >&2
    exit 1
  }
  
  source "$SCRIPT_DIR/helpers/logging_helper.sh"
  source "$SCRIPT_DIR/helpers/common_helper.sh"
  
  if [ -f "$PROJECT_ROOT/setup/utility_files/fs_setup_shortcuts" ]; then
    source "$PROJECT_ROOT/setup/utility_files/fs_setup_shortcuts"
  else
    log_error "Could not find fs_setup_shortcuts file"
    exit 1
  fi
  
  if [ -n "$INSTALLATION_LOG_FILE" ]; then
    mkdir -p "$(dirname "$INSTALLATION_LOG_FILE")"
    touch "$INSTALLATION_LOG_FILE"
  fi
}

is_container_running() {
  local container="$1"
  [ -n "$(podman ps --filter "name=${container}" -q)" ]
}

is_container_exists() {
  local container="$1"
  [ -n "$(podman ps -a --filter "name=${container}" -q)" ]
}

backup_mysql_database() {
  log_subtitle "Step 1: Backing up MySQL database"
  
  if ! is_container_running "$MYSQL_CONTAINER"; then
    log_warning "MySQL container '$MYSQL_CONTAINER' is not running. Skipping backup step."
    return 0
  fi
  
  log_message "Creating backup of all databases..."
  if podman exec "$MYSQL_CONTAINER" mysqldump -u root -h 127.0.0.1 --all-databases > "$BACKUP_FILE" 2>>"$INSTALLATION_LOG_FILE"; then
    log_success "Backup created successfully at: $BACKUP_FILE"
  else
    log_error "Failed to create backup"
    exit 1
  fi
}

stop_mysql_container() {
  if is_container_running "$MYSQL_CONTAINER"; then
    log_message "Stopping MySQL container..."
    if podman stop "$MYSQL_CONTAINER" >>"$INSTALLATION_LOG_FILE" 2>&1; then
      log_success "MySQL container stopped"
    else
      log_warning "Failed to stop MySQL container, attempting to remove anyway..."
    fi
  fi
}

remove_mysql_container() {
  if is_container_exists "$MYSQL_CONTAINER"; then
    log_message "Removing MySQL container..."
    if podman rm "$MYSQL_CONTAINER" >>"$INSTALLATION_LOG_FILE" 2>&1; then
      log_success "MySQL container removed"
    else
      log_error "Failed to remove MySQL container"
      exit 1
    fi
  else
    log_message "MySQL container '$MYSQL_CONTAINER' does not exist. Skipping removal."
  fi
}

stop_and_remove_mysql_container() {
  log_subtitle "Step 2: Stopping and removing MySQL container"
  stop_mysql_container
  remove_mysql_container
}

authenticate_azure() {
  log_message "Authenticating with Azure"
  
  if _fs_azure_login; then
    log_success "Azure login completed"
  else
    log_error "Azure login failed"
    exit 1
  fi
}

login_aws_ecr() {
  log_message "Logging into AWS ECR..."
  
  if aws ecr get-login-password --region "$ECR_REGION" | podman login --username AWS --password-stdin "$ECR_REGISTRY" >>"$INSTALLATION_LOG_FILE" 2>&1; then
    log_success "Successfully logged into AWS ECR"
  else
    log_error "Failed to login to AWS ECR"
    exit 1
  fi
}

pull_mysql_image() {
  log_message "Pulling MySQL image: $MYSQL_IMAGE"
  
  if podman pull "$MYSQL_IMAGE" >>"$INSTALLATION_LOG_FILE" 2>&1; then
    log_success "MySQL image pulled successfully"
  else
    log_error "Failed to pull MySQL image"
    exit 1
  fi
}

authenticate_and_pull_latest_image() {
  log_subtitle "Step 3: Logging into AWS ECR and pulling MySQL image"
  authenticate_azure
  login_aws_ecr
  pull_mysql_image
}

start_mysql_service() {
  log_subtitle "Step 4: Starting MySQL service"
  log_message "Starting MySQL service using compose_fs_service..."
  
  _fs_podman_enable_docker_compatibility
  
  if compose_fs_service mysql; then
    log_success "MySQL service started"
  else
    log_error "Failed to start MySQL service"
    exit 1
  fi
}

wait_for_mysql_ready() {
  log_message "Waiting for MySQL container to be ready..."
  sleep 5
  
  local max_attempts=30
  local attempt=0
  
  while [ $attempt -lt $max_attempts ]; do
    if podman exec "$MYSQL_CONTAINER" mysqladmin ping -u root -h 127.0.0.1 --silent 2>/dev/null; then
      log_success "MySQL container is ready"
      return 0
    fi
    attempt=$((attempt + 1))
    sleep 2
  done
  
  log_error "MySQL container did not become ready within expected time"
  exit 1
}

create_database() {
  log_subtitle "Step 5: Creating database"
  log_message "Creating database '$DATABASE_NAME' if it doesn't exist..."
  
  if podman exec -i "$MYSQL_CONTAINER" bash -c "mysql -u root -e 'CREATE DATABASE IF NOT EXISTS $DATABASE_NAME'" >>"$INSTALLATION_LOG_FILE" 2>&1; then
    log_success "Database '$DATABASE_NAME' created/verified"
  else
    log_error "Failed to create database"
    exit 1
  fi
}

set_updated_version() {
  log_message "Setting FS-Jarvis version to 1.0.1..."
  touch "$FS_JARVIS_STATE_FILE"
  echo "FS_JARVIS_VERSION=1.0.1" > "$FS_JARVIS_STATE_FILE"
}

import_backup() {
  log_subtitle "Step 6: Importing backup file"
  
  if [ ! -f "$BACKUP_FILE" ] || [ ! -s "$BACKUP_FILE" ]; then
    log_error "Backup file not found or is empty. Skipping import."
    log_message "If you need to restore data, ensure a backup was created in step 1."
    exit 1 
  fi
  
  log_message "Importing backup file: $BACKUP_FILE"
  log_message "This may take a few minutes depending on the backup size..."
  
  if podman exec -i "$MYSQL_CONTAINER" mysql -u root < "$BACKUP_FILE" >>"$INSTALLATION_LOG_FILE" 2>&1; then
    if  podman exec -i "$MYSQL_CONTAINER" mysql -u root -e "USE itildesk1; SELECT COUNT(*) FROM accounts limit 1" >>"$INSTALLATION_LOG_FILE" 2>&1; then
        log_success "Backup imported successfully"
        return 0
    fi    
  fi

  log_error "Failed to import backup file"
    log_warning_with_icon "You can still manually import the backup file using your SQL editor:"
    echo ""
    echo "           📁 Backup file: $BACKUP_FILE"
    echo "           💡 Connect to MySQL at localhost:3308 and import the file"
    echo ""
    exit 1
}

restart_fs_jarvis() {
    log_subtitle "Step 7: Restarting FS-Jarvis"
    podman machine stop
    _fs_setup_start
    log_success "FS-Jarvis restarted successfully"
}

setup() {
  mkdir -p "$BACKUP_DIR"
  log_title "MySQL Version Update(v8.4.5)"
  
  backup_mysql_database
  stop_and_remove_mysql_container

  authenticate_and_pull_latest_image
  start_mysql_service
  wait_for_mysql_ready

  create_database
  import_backup
  
  set_updated_version
  restart_fs_jarvis
  log_message "Update process completed successfully!"
}

init_environment
setup

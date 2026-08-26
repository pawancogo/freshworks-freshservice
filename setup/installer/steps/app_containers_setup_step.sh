#!/usr/bin/env bash

validate_container_status() {
  local container=$1
  local command=$2
  podman exec -it "$container" bash -c "$command" > /dev/null 2>&1
  if [ $? -ne 0 ]; then
    log_warning "Container: $container is not running."
    return 1
  fi
}

is_installed_successfully() {
  validate_container_status mysql_server 'mysql --version' && \
  validate_container_status rails_app_server 'rails --version' && \
  validate_container_status ember_server 'ember --version' && \
  validate_container_status sidekiq_server 'sidekiq --version'
}

setup_mysql() {
  log_message "Setting up MYSQL container"
  init_arm64_shell_environment
  enable_docker_compatibility
  COMPOSE_PROJECT_NAME=freshservice docker-compose -f setup/docker-compose.yml up -d mysql
  run_with_loading_state "Waiting for MySQL process to be up" "podman exec -i mysql_server mysqladmin ping -h localhost -u root >/dev/null 2>&1" "MySQL server is up!"
  podman exec -i mysql_server bash -c 'mysql -u root -e "CREATE DATABASE IF NOT EXISTS itildesk1; CREATE DATABASE IF NOT EXISTS itildesk_test;"'
  log_success "MySQL container is up and can be accessed at localhost:3307."
}

authenticate_aws_ecr() {
  aws ecr get-login-password --region us-east-1 | podman login --username AWS --password-stdin 442227716440.dkr.ecr.us-east-1.amazonaws.com
}

pull_dockerio_images() {
  podman pull docker.io/arm64v8/mysql:8.4.5 --tls-verify=false
  podman pull docker.io/arm64v8/redis:4.0 --tls-verify=false
  podman pull docker.io/arm64v8/memcached:1.5 --tls-verify=false
}

pull_images_from_ecr() {
  log_message "Pulling images from ECR. This might take a while."
  for image in "${ITILDESK_CONTAINER_IMAGES[@]}"; do
    pull_ecr_image "$image" &
  done
  wait
  log_success "Images pulled from ECR"
}

create_podman_network() {
  if ! podman network exists freshservice-pods-network; then
    run_as_sudo podman network create freshservice-pods-network
  else
    log_warning "Network freshservice-pods-network already exists. Skipping creation."
  fi
}

validate_port_dependencies() {
  local required_open_ports=(3000 4000 4200 3308 30001 30002)
  local busy_ports=()

  for port in "${required_open_ports[@]}"; do
    if lsof -i:"$port" >/dev/null; then
      busy_ports+=("$port")
    fi
  done
  # return if no busy ports
  if [ ${#busy_ports[@]} -eq 0 ]; then
    echo "No busy ports found. Proceeding with installation."
    return
  fi
  local busy_ports_string=$(printf "%s " "${busy_ports[@]}")
  get_user_confirmation "The following ports are currently in use: $busy_ports_string. Please stop those applications gracefully before proceeding or bind them to different port by updating setup/docker-compose.yml . Choosing 'Cancel' will halt the script execution."
  # kill all busy ports
#  for port in "${busy_ports[@]}"; do
#    run_as_sudo lsof -ti:"$port" | xargs kill -9
#  done
}

compose_fs_service() {
  UID=$(id -u) FORMSERV_API_KEY=$(get_fwss_secret formserv-api-token) FROALA_API_KEY=$(get_fwss_secret froala-editor-key) COMPOSE_PROJECT_NAME=freshservice docker-compose -f setup/docker-compose.yml  -f setup/docker-compose-dev.yml up -d "$1" --no-recreate
}

boot_app_containers() {
  log_subtitle "Setting up containers"
  compose_fs_service rails_app
  run_with_loading_state "Waiting for Rails process to be up" 'curl -s localhost:3000' "Rails server is up! and can be accessed at localhost:3000 & localhost:4000"

#  compose_fs_service rspec
  compose_fs_service sidekiq
  run_with_loading_state "Waiting for Sidekiq container to be up" "podman ps --filter "name=sidekiq_server" --filter "status=running" --noheading" "Sidekiq server is up! and running"
  compose_fs_service ember_server
  run_with_loading_state "Waiting for Ember container to be up" "curl -s http://localhost:4200/a/index.html" "Ember server is up! and can be accessed at localhost:4200"
  log_subtitle "Freshservice containers are up and running"
}

change_container_prompt_style() {
  local container=$1
  local container_shell_identifier=$2
  local command="echo 'export PS1=\"\[\033[1;34m\][podman-${container_shell_identifier}-\${RAILS_ENV}-container] \[\033[1;36m\]\w\[\033[0m\]\$ \"' >> ~/.bashrc"
  podman exec -it "$container" bash -c "touch ~/.bashrc"
  podman exec -it "$container" bash -c "$command"
}

style_containers_shell_prompt() {
  log_subtitle "Styling containers shell prompt"
  change_container_prompt_style mysql_server mysql
  change_container_prompt_style redis_server redis
  change_container_prompt_style rails_app_server rails
  change_container_prompt_style ember_server ember
  podman container start sidekiq_server
  change_container_prompt_style sidekiq_server sidekiq
  log_success "Containers shell prompt styled."
}

install() {
  create_podman_network
  validate_port_dependencies
#  pull_dockerio_images
  authenticate_aws_ecr
  pull_images_from_ecr
  setup_mysql
  show_troubleshooting_guide "$APP_CONTAINERS_TROUBLESHOOTING_MESSAGE"
  boot_app_containers
  style_containers_shell_prompt
}

execute_step
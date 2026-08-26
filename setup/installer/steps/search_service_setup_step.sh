#!/usr/bin/env bash

is_installed_successfully() {
  bash -c 'curl search-service:8080' > /dev/null 2>&1
}

navigate_or_setup_repo() {
  show_troubleshooting_guide "$GIT_CLONE_TROUBLESHOOTING_MESSAGE"
  if [ -d "search-service" ]; then
    log_warning "search-service repo already exists. Skipping cloning."
#    run_safely git pull origin master
  else
    git clone git@github.com:freshdesk/search-service.git
  fi
  cd search-service
  run_safely git fetch origin master
  run_safely git checkout master
  run_safely git fetch origin master && git reset --hard origin/master
  git checkout "$SEARCH_SERVICE_COMPATIBLE_GIT_HEAD"
  if [ "$(git rev-parse HEAD)" != "$SEARCH_SERVICE_COMPATIBLE_GIT_HEAD" ]; then
    log_warning_with_icon "Unable to switch to $SEARCH_SERVICE_COMPATIBLE_GIT_HEAD. Ensure HEAD is at using git checkout $SEARCH_SERVICE_COMPATIBLE_GIT_HEAD."
  else
    echo "Checked out to $SEARCH_SERVICE_COMPATIBLE_GIT_HEAD"
  fi
  cd ..
  cp itildesk/setup/utility_files/search-service-compose.yml search-service/docker-compose.yml
  log_message "Proceeding with search-service repo at $(pwd)/search-service"
  cd search-service
}

pull_dockerio_images() {
   podman pull docker.io/moby/buildkit --tls-verify=false
}

pull_images_from_ecr() {
  log_message "Pulling images from ECR"
  for image in "${SEARCH_SERVICE_CONTAINER_IMAGES[@]}"; do
    pull_ecr_image "$image" &
  done
  wait
  log_success "Images pulled from ECR"
}

setup_images_and_containers() {
  log_message "Building required images"
  init_arm64_shell_environment
  enable_docker_compatibility
  pull_images_from_ecr
#  docker-compose build --no-cache --build-arg NAME="$USER_AZURE_USERNAME" --build-arg PASS="$USER_AZURE_PASSWORD"
  #  cat docker-compose.yml
  log_message "Setting up containers"
  docker-compose up -d
  run_with_loading_state "Waiting for Search service process to be up" 'curl -s search-service:8080' "Search service is up!"
  log_success "Search service is up! and can be accessed at search-service:8080"
}

install() {
  log_subtitle "Setting up search service"
#  get_azure_credentials
  cd .. # Assuming itildesk and search-service repo are setup in the same directory
  navigate_or_setup_repo
  log_message "Adding search-service to /etc/hosts for existing setup compatibility"
  if ! grep -E "^127\.0\.0\.1[[:space:]]+search-service$" /etc/hosts; then
    run_as_sudo bash -c 'echo "127.0.0.1 search-service" >> /etc/hosts'
  fi
  setup_images_and_containers
  cd ../itildesk || exit # navigate back
}

execute_step
#!/usr/bin/env bash


is_installed_successfully() {
  run_safely podman machine start
  if ! command -v podman &>/dev/null; then
		echo "Podman command not found. Returning 1"
		return 1
	fi

	if ! podman machine ssh uname -m &>/dev/null; then
		echo "Podman machine improper. Returning 1"
		return 1
	fi

	if [[ ! -f "$PODMAN_MACHINE_CUSTOM_CONFIG_FILE" ]]; then
		echo "Custom config file not found. Returning 1"
		return 1
	fi

	if grep '"FsInstallerMachine"' "$PODMAN_MACHINE_CUSTOM_CONFIG_FILE" | awk -F: '{gsub(/[ ,]/,"",$2); print $2}' | grep -qv 'true'; then
		echo "Config file does not contain 'true'. Returning 1"
		return 1
	fi

	echo "All conditions met. Returning 0"
	return 0
}


cleanup_x86_64_podman() {
  log_subtitle "Cleaning up x86_64 podman if exists."
  init_x86_64_shell
  clean_podman_and_docker_packages
  (run_as_sudo rm -rf "$(which podman)") || true
  (run_as_sudo rm -rf "$(which podman-compose)") || true
  log_success "Cleanup done."
  init_arm64_shell_environment
}

clean_podman_and_docker_packages() {
  safe_uninstall_brew_package podman
  run_safely_as_sudo docker
  run_safely_as_sudo docker-compose # sudo - possible symlinks
  run_safely_as_sudo podman-compose
  run_safely_as_sudo podman-desktop
}

clean_up_existing_setup() {
  run_safely podman machine reset --force --log-level=debug
  cleanup_x86_64_podman

  log_subtitle "Cleaning up ARM64 podman & configurations if exists."
  init_arm64_shell_environment
  run_safely_as_sudo pkill vfkit
  run_safely_as_sudo pkill gvproxy
  run_safely_as_sudo rm -rf /opt/podman
  run_safely_as_sudo rm -rf ~/.config/containers
  clean_podman_and_docker_packages
  run_safely_as_sudo rm -f /usr/local/bin/docker
  run_safely_as_sudo rm -f /usr/local/bin/docker-compose
  rm -rf ~/.ssh/podman-machine-default
  rm -rf ~/.ssh/podman-machine-default.pub
  rm -rf ~/.local/share/containers
  rm -rf ~/.config/containers
  log_success "Cleanup done."
}

install_podman_with_deps() {
  log_subtitle "Installing podman with dependencies"
#  brew install docker-compose
  rm -f podman-installer-macos-arm64.pkg || true
  curl -L -o podman-installer-macos-arm64.pkg https://github.com/containers/podman/releases/download/v5.3.2/podman-installer-macos-arm64.pkg
  run_as_sudo installer -pkg podman-installer-macos-arm64.pkg -target ~
  install_brew_package podman-compose
  install_brew_package docker-compose
  run_safely brew install podman-desktop # Mac App might not be cleaned.
  run_safely source ~/.zshrc
  if [[ "$PATH" == *"/opt/podman/bin"* ]]; then
    echo "/opt/podman/bin is in the PATH"
  else
    echo "/opt/podman/bin is NOT in the PATH. Setting in zshrc"
    echo 'export PATH="$PATH:/opt/podman/bin"' >> ~/.zshrc
    run_safely source ~/.zshrc
  fi
  log_message "Symlinking podman to docker"
  run_safely echo "$(which podman)"
  run_safely echo "$(which podman-compose)"
  run_as_sudo ln -sf "$(which podman)" /usr/local/bin/docker > >(tee /dev/tty >> "$INSTALLATION_LOG_FILE")
#  run_safely ln -sf "$(which podman-compose)" /usr/local/bin/docker-compose
  run_safely echo "$(which docker)"
  run_safely echo "$(which docker-compose)"
  run_safely rm -f podman-installer-macos-arm64.pkg
  log_success "Podman installed successfully."
}

setup_podman_machine_logctl(){
  podman machine ssh "sudo rm  /etc/systemd/journald.conf && sudo tee /etc/systemd/journald.conf > /dev/null <<'EOF'
  [Journal]
  SystemMaxFileSize=10M
  SystemMaxUse=100M
  RuntimeMaxUse=50M
  EOF"
  podman machine ssh "sudo systemctl restart systemd-journald"
}

setup_podman_machine() {
  log_message "Setting up podman machine"
  podman machine init --cpus 8 --memory 12000 --disk-size 150
  podman machine set --rootful --log-level=debug
  podman machine start
  podman machine ssh <<'EOF'
    sudo dd if=/dev/zero of=/var/swap-file bs=1024 count=6000000
    sudo chmod 600 /var/swap-file
    sudo mkswap /var/swap-file
    sudo swapon /var/swap-file
    echo "/var/swap-file none swap sw 0 0" | sudo tee -a /etc/fstab
EOF
  setup_podman_machine_logctl
  run_as_sudo /opt/podman/bin/podman-mac-helper install
  enable_docker_compatibility
  run_safely podman machine stop && podman machine start
  log_success "Podman machine setup completed."
}

copy_configurations() {
  cp setup/utility_files/containers.conf ~/.config/containers/containers.conf
  cp setup/utility_files/storage.conf ~/.config/containers/storage.conf
}

tag_machine_with_fs_installer() {
  mkdir -p "$(dirname "$PODMAN_MACHINE_CUSTOM_CONFIG_FILE")"
  echo "LS Podman custom config: $(ls -l $PODMAN_MACHINE_CUSTOM_CONFIG_FILE)"

  cat > "$PODMAN_MACHINE_CUSTOM_CONFIG_FILE" <<EOF
  {
    "FsInstallerMachine": true
  }
EOF
}

install() {
  clean_up_existing_setup
  get_user_confirmation "For better experience, uninstall Podman Desktop application, if installed manually instead of brew."
  install_podman_with_deps
  setup_podman_machine
  tag_machine_with_fs_installer
}

execute_step
copy_configurations
show_quick_tips "$DOCKER_QUICK_TIPS_MESSAGE"
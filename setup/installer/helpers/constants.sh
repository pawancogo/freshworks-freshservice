#!/usr/bin/env bash

declare -r STEP_TITLES=(
  "Setting up prerequisites"
  "Node and NVM Installation"
  "Fetch FWSS Secrets"
  "Podman Setup"
  "Docker Sync Setup"
  "Freshservice App Containers Setup"
  "Search Service Setup"
  "Bootstrap Dev & Rspec Accounts"
)

declare -r STEP_SCRIPTS=(
  "prerequisites_setup.sh"
  "nvm_node_install_step.sh"
  "fwss_secrets_fetch_step.sh"
  "podman_setup_step.sh"
  "docker_sync_setup_step.sh"
  "app_containers_setup_step.sh"
  "search_service_setup_step.sh"
  "bootstrap_dev_and_test_accounts.sh"
)

declare -r ITILDESK_CONTAINER_IMAGES=(
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/mysql:8.4.5"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/redis:4.0"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/memcached:1.5"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk:dev_fe_m1_v2"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk:arm-be-ruby3.4"
)

declare -r SEARCH_SERVICE_CONTAINER_IMAGES=(
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/search-service-opensearch:latest"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/search-service-crawler:latest"
  "442227716440.dkr.ecr.us-east-1.amazonaws.com/itildesk-dev/search-service-web:latest"
)

declare -r SEARCH_SERVICE_COMPATIBLE_GIT_HEAD='2fbe9b3a4191ccfc21e4788b21e588117da9e64e'

declare -r INSTALLATION_LOG_FILE="$(pwd)/setup/logs/installation.log"
declare -r PATCH_FILE="$(pwd)/setup/localsetup.patch"
declare -r PODMAN_MACHINE_CUSTOM_CONFIG_FILE="$HOME/.config/containers/podman/.fs-custom-config.json"

declare -r BREW_QUICK_TIPS_MESSAGE=$(cat <<EOF
  -  Most of us have enabled Rosetta-based terminal by default. This causes any brew package to be installed in x86_64.
  -  Please ensure you are using an ARM64 terminal. You can validate this by running the 'brew config' command.
  -  If you want to switch to ARM64 based brew going forward, use \`eval "\$(/opt/homebrew/bin/brew shellenv)"\`.
EOF
)

declare -r CHROMIUM_TROUBLESHOOTING_MESSAGE=$(cat <<EOF
  Chromium browser may remain open, causing the script to hang.
  Close the Chromium application manually and rerun the script if necessary.
EOF
)

declare -r DOCKER_QUICK_TIPS_MESSAGE=$(cat <<EOF
  Podman is a robust Docker alternative. All Docker commands will seamlessly work as Podman commands on your system.
  Use the Podman Desktop App to explore containers, images, and volumes.
  Watch this video for a quick Docker intro: https://youtu.be/gAkwW2tuIqE?si=wkhxMMLb_6g3-FsL
EOF
)

declare -r DOCKER_SYNC_QUICK_TIPS=$(cat <<EOF
  Docker Sync ensures efficient one-way file syncing from host to container, offering better performance than volume mounts.
  Limitations: Deleted files on the host are not removed in the container. Use \`fs-jarvis reboot\` to clean and reboot containers.
  Rarely, syncing may fail. Restart the sync process using the \`fs-jarvis restart-codesync\` command if needed.
EOF
)

declare -r APP_CONTAINERS_TROUBLESHOOTING_MESSAGE=$(cat <<EOF
  Containers taking too long to start? Check logs in Podman Desktop for insights. If RAILS logs are stuck, go to TTY and press enter.
  RAILS containers may wait for user input(e.g., byebug or github passphrase prompts during gem installation).
  Restart if issues persist.
EOF
)

declare -r GIT_CLONE_TROUBLESHOOTING_MESSAGE=$(cat <<EOF
  Some users have configured GitHub only in the GitHub Desktop app, which may cause the \`git clone\` command to fail.
  In such cases, manually clone the repository into the $(realpath "$(pwd)/..") folder and retry the installation process.
EOF
)

declare -r FRESHSERVICE_TROUBLESHOOTING_MESSAGE=$(cat <<EOF
  Known issues with the current Freshservice application setup:
   - Unknown method errors with User model like \`freshid_authorization\`.
     Try restarting the Rails server container using \`podman restart rails_app_server\`.
   - Application hangs after a restart or pulling the latest code. This is caused by Sprockets gem caching issues.
     Ensure this by running \`watch -n 5 du -sh tmp/cache/assets/sprockets\` in the Rails container and monitor folder size changes.
     Note: For frontend developers, there is no immediate solution. If you are not working on the frontend,
           try stopping the Ember container after the build completes, to stop this from happening repeatedly.
EOF
)

declare -r EXPECTED_NODE_VERSION="22.14"

declare -r EXPECTED_PATTERN="^v22\.14\.[0-9]+.*$"

declare -r HAYSTACK_AUTH_TOKEN="OTA2MzllOWRjM2Q5OTk1YjgyNmNiODE1NDhkYzFkZjQ="

declare -r HAYSTACK_PRODUCT="fs-jarvis"

declare -r HAYSTACK_STAGING_URL="https://rum.stage.haystack.es/${HAYSTACK_PRODUCT}/_logs"



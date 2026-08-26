mkdir -p ~/bin
touch ~/.zshrc
rm -f ~/bin/fs-jarvis
if ! (cat ~/.zshrc | grep  '^export PATH="$HOME/bin:$PATH"$') > /dev/null 2>&1; then
  echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc
fi
chmod -R 777 setup
chmod -R +x setup
echo 'if [ "$(basename "$(pwd)")" != "itildesk" ]; then
  echo "Error: This installer must be run from the itildesk directory."
  exit 1
fi
./setup/installer/main.sh "$@"' >> ~/bin/fs-jarvis
chmod +x ~/bin/fs-jarvis
source ~/.zshrc > /dev/null 2>&1
echo -e "\033[34mfs-jarvis\033[0m installed successfully!"
echo "Version: $(fs-jarvis --version)."
echo -e "Use the '\033[34mfs-jarvis\033[0m' CLI from the itildesk directory to get started."
echo -e "Note: Please run 'source ~/.zshrc' or use new terminal to use the '\033[34mfs-jarvis\033[0m' CLI."
## call installation completed tracking
source "$(dirname "$0")/installer/helpers/metrics_tracker_helper.sh"
source "$(dirname "$0")/installer/helpers/constants.sh"
init_metrics_tracking
track_tool_installation_completed

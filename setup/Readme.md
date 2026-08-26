# One-Command Installation Guide

## 🚀 Installation Steps

<details open>
<summary><b>Step 1: Set up fs-jarvis installer</b> (One-time setup)</summary>

Navigate to the `itildesk` project directory and run:
```bash
bash setup/install-fs-jarvis.sh && source ~/.zshrc
```
</details>

<details open>
<summary><b>Step 2: Install itildesk project</b></summary>

```bash
fs-jarvis install
```
**Note:** In case of temporary issues, rerun using the same command.
</details>

---

## 🛠️ Fs-Jarvis CLI Commands

<details>
<summary><b>Verify installation status</b></summary>

```bash
fs-jarvis installation-logs
```
</details>

<details>
<summary><b>Start the application after system restart</b></summary>

```bash
fs-jarvis start
```
</details>

<details>
<summary><b>Restart app containers (Rails, Sidekiq, Ember) without bootstrapped data loss</b></summary>

```bash
fs-jarvis reboot
```
</details>

<details>
<summary><b>Completely clean and restart the installation</b></summary>

```bash
fs-jarvis reset
```
</details>

<details>
<summary><b>Restart code synchronization</b></summary>

```bash
fs-jarvis restart-codesync
```
**Note:** Use this when file changes are not reflecting in the containers.
</details>

<details>
<summary><b>Update MySQL container to latest version</b></summary>

```bash
fs-jarvis update
```
**Note:** This command will:
1. Backup all MySQL databases to `setup/logs/backup_files.sql`
2. Stop and remove the existing MySQL container
3. Authenticate with Azure and AWS ECR
4. Pull the latest MySQL image (8.4.5)
5. Start the MySQL service
6. Create the database if it doesn't exist
7. Automatically import the backup file to restore your data

The backup file is saved at `setup/logs/backup_files.sql` for your reference.
</details>

<details>
<summary><b>View all supported commands</b></summary>

```bash
fs-jarvis --help
```
</details>

---

## 📚 Development How-To's

<details>
<summary><b>Run Ember tests/lints</b></summary>

```bash
fs-jarvis container-bash --ember
```
Then in container bash:
```bash
ember test -s
```
</details>

<details>
<summary><b>Use Rails console/rubocop</b></summary>

```bash
fs-jarvis container-bash --rails
```
Then in container bash:
```bash
bundle exec rails c
```
</details>

<details>
<summary><b>Run RSpecs</b></summary>

```bash
fs-jarvis container-bash --rails-test
```
Then in container bash:
```bash
bundle exec rspec <SPEC_FILE_NAME>
```
</details>

<details>
<summary><b>View combined logs of Freshservice containers and Docker-sync</b></summary>

```bash
fs-jarvis logs
```
</details>

<details>
<summary><b>Debug Redis</b></summary>

```bash
podman exec -it redis_server bash
```
Then in container bash:
```bash
redis-cli monitor
```
</details>

---

## 🐳 Container Management

<details>
<summary><b>View all containers</b></summary>

```bash
podman ps -a
```
</details>

<details>
<summary><b>Check logs of a specific container</b></summary>

**Using CLI:**
```bash
podman logs -f <CONTAINER_NAME>
```

**Using GUI:**
1. Open the Podman Desktop app.
2. Click on the container name.
3. Navigate to the logs section.
4. For debugging with `byebug`, use the TTY section.
</details>

<details>
<summary><b>Get into a container terminal</b></summary>

```bash
podman exec -it <CONTAINER_NAME> bash
```
**Note:** By default, the Rails container is set with the development environment.  
For the test environment, it is recommended to use `fs-jarvis container-bash --rails-test`.
</details>

<details>
<summary><b>Restart a container</b></summary>

```bash
podman restart <CONTAINER_NAME>
```
**Example:** `podman restart sidekiq_server`
</details>

<details>
<summary><b>Download files from a container</b></summary>

```bash
podman cp <CONTAINER_NAME>:<SOURCE_PATH> <DESTINATION_PATH>
```
**Example:** `podman cp rails_app_server:/home/rails-user/itildesk/log/development.log ./local_logs/`
</details>

---

## 🔧 Common Troubleshooting

<details>
<summary><b>File changes not reflecting in containers</b></summary>

Try restarting the code synchronization:
```bash
fs-jarvis restart-codesync
```
</details>

<details>
<summary><b>Container fails to start or crashes</b></summary>

1. Check container logs:
```bash
podman logs -f <CONTAINER_NAME>
```

2. Try restarting the specific container:
```bash
podman restart <CONTAINER_NAME>
```

3. If the issue persists, try a full reset:
```bash
fs-jarvis reset
```
</details>

<details>
<summary><b>Deleted files are not cleaned in the container (common after branch switch)</b></summary>
To delete and recreate app containers without data loss, run:
```bash
fs-jarvis reboot
```
</details>

<details>
<summary><b>Installation fails or hangs</b></summary>

1. Check installation logs:
```bash
fs-jarvis installation-logs
```

2. Stop all containers and retry:
```bash
podman stop $(podman ps -aq)
fs-jarvis install
```

3. For persistent issues, perform a complete reset:
```bash
fs-jarvis reset
```
</details>

---

## 📖 Additional Resources

For more information, refer to:  
https://confluence.freshworks.com/x/eUQGI

For known issues and troubleshooting, refer to:  
https://confluence.freshworks.com/x/531rI
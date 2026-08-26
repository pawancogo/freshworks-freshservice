cd /home/ember-user/itildesk/frontend || exit
#if [ -n "${FROALA_API_KEY}" ] && ! sed -i "s/'FROALA_API_KEY'/'${FROALA_API_KEY}'/g" /home/ember-user/itildesk/frontend/config/local.js > /dev/null 2>&1 ; then
#  echo "Unable to set FROALA_API_KEY in formserv.yml. Use ${FROALA_API_KEY}"
#fi
#chown -R 0:0 /home/ember-user/itildesk
#chmod -R 755 frontend/.husky
git config --global core.sshCommand "ssh"
#git config --global core.sshCommand "ssh -i ~/.ssh/id_ed25519"
git config --global --add safe.directory /home/ember-user/itildesk
until curl -s http://localhost.freshservice-dev.com:3000 > /dev/null; do
  echo 'Waiting for Rails App server...'; sleep 20;
done;

# create user if not exists
if [ -n "${HOST_USER_ID}" ]; then
  echo "HOST_USER_ID is set to ${HOST_USER_ID} - checking for user existence"
  if ! id -u "${HOST_USER_ID}" >/dev/null 2>&1; then
    echo "Creating user with UID ${HOST_USER_ID}"
    userdel -r ember-user || true
    useradd -u "${HOST_USER_ID}" -m ember-user

    mkdir -p /home/ember-user/.npm
    chown -R ember-user:ember-user /home/ember-user/.npm

    mkdir -p /home/ember-user/.ssh
    cp /root/.ssh/* /home/ember-user/.ssh/
    chown -R ember-user:ember-user /home/ember-user/.ssh
    chmod 700 /home/ember-user/.ssh
    chmod 600 /home/ember-user/.ssh/id_*
    chmod 644 /home/ember-user/.ssh/*.pub
  else
    id -u "${HOST_USER_ID}"
    echo "User with UID ${HOST_USER_ID} already exists"
  fi
else
  echo "HOST_USER_ID is not set. Skipping user creation."
fi

# set current user to ember-user
export USER=ember-user
npm config set cache /home/ember-user/.npm --global

npm install
npm install -g ember-cli@3.28.6
ember serve --host 0.0.0.0

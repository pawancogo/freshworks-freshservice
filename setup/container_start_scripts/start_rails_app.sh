#if [ -n "${FORMSERV_API_KEY}" ] ; then
#  echo "Replacing FORMSERV_API_KEY in formserv.yml with value from \$FORMSERV_API_KEY and making it read-only."
#  sed -i "s/FORMSERV_API_KEY/${FORMSERV_API_KEY}/g" /home/rails-user/itildesk/config/formserv.yml
#  sed -i 's/connection_timeout: 25/connection_timeout: 2500/' /home/rails-user/itildesk/config/formserv.yml
#  sed -i 's/open_connection_timeout: 25/open_connection_timeout: 2500/' /home/rails-user/itildesk/config/formserv.yml
#fi
git config --global core.sshCommand "ssh"
#apt-get update && apt-get install netcat -y
git config --global --add safe.directory /home/rails-user/itildesk
#chown -R 0:0 /home/rails-user/itildesk
until nc -zv redis 6379 > /dev/null; do echo 'Waiting for Redis...'; sleep 10; done;
until nc -zv memcached 11211 > /dev/null; do echo 'Waiting for Memcached...'; sleep 10; done;
until nc -zv mysql 3306 > /dev/null; do echo 'Waiting for MySQL...'; sleep 10; done;
if [ -n "${GEM_CONTRIBSYS_KEY}" ] ; then
  echo "GEM_CONTRIBSYS_KEY is set. Proceeding with bundle install."
  bundle config gems.contribsys.com "$GEM_CONTRIBSYS_KEY"
else
  echo "GEM_CONTRIBSYS_KEY is not set. Skipping bundle install."
fi
# bundle install && rm -f /home/rails-user/itildesk/tmp/pids/server.pid
bundle install && rm -f /home/rails-user/itildesk/tmp/pids/server.pid
#RAILS_ENV=development DATABASE_URL=mysql2://mysql/itildesk1?local_infile=true API_LAYER=true bundle exec rails server -b 0.0.0.0 -P /home/rails-user/itildesk/tmp/pids/server.pid
RAILS_ENV=development bundle exec rails server -b 0.0.0.0 -P /home/rails-user/itildesk/tmp/pids/server.pid
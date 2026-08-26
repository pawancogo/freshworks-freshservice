require 'resque/server'
# require 'resque-retry'
# require 'resque-retry/server'
# require 'resque/status_server'
# require 'resque/job_with_status'
require 'resque/failure/multiple'
require 'resque/failure/redis'
require 'resque_scheduler'
require 'resque_scheduler/server'

Dir[Rails.root.join("app/jobs/*.rb").to_s].each { |file| require file }

require 'erb'
config = YAML.unsafe_load(ERB.new(File.read(Rails.root.join("config/redis.yml").to_s)).result)["resque"][Rails.env]

if config
  connection_config = {host: config["host"], port: config["port"]}
  connection_config[:db] = config["db"] if config["db"]
  connection_config[:password] = config["password"] unless Rails.env.development? || Rails.env.test?
  Resque.redis = Redis::Namespace.new("#{config['namespace']}:resque", redis: Redis.new(connection_config))
end

Resque::Server.use Rack::Auth::Basic do |username, password|
  username == 'freshdesk'
  password == 'USD40$'
end

Resque::Plugins::Status::Hash.expire_in = (7 * 24 * 60 * 60) # 1 week in seconds

# Exclude sending actual emails in these environments
# Resque::Mailer.excluded_environments = [:test, :cucumber, :development]

# Resque::Failure::MultipleWithRetrySuppression.classes = [Resque::Failure::Redis]
# Resque::Failure.backend = Resque::Failure::MultipleWithRetrySuppression

# Dirty hack to reduce the meta queries for each resque.
# http://ablogaboutcode.com/2012/03/08/reducing-metadata-queries-in-resque/
Resque.before_first_fork do
  Sharding.all_shards.each do |shard|
    Sharding.run_on_shard(shard) do
      ActiveRecord::Base.send(:subclasses).each do |model|
        next if model.abstract_class?
        begin
          ActiveRecord::Base.connection.schema_cache.columns_hash(model.table_name)
          ActiveRecord::Base.connection.schema_cache.primary_keys(model.table_name)
        rescue
        end
      end
    end
    Sharding.run_on_shard(shard) do
      Sharding.run_on_replica do
        ActiveRecord::Base.send(:subclasses).each do |model|
          next if model.abstract_class?
          begin
            ActiveRecord::Base.connection.schema_cache.columns_hash(model.table_name)
            ActiveRecord::Base.connection.schema_cache.primary_keys(model.table_name)
          rescue
          end
        end
      end
    end
  end
end

# Resque.before_fork do
#   if defined?(GC)
#     t0 = Time.now
#     GC.start
#     puts "Out-Of-Bound GC finished in #{Time.now - t0} sec"
#   end
# end

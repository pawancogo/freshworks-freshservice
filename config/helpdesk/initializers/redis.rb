# frozen_string_literal: true
# rubocop:disable Style/GlobalVars, Cop/CopDisableFinder -- legacy initializer relies on global Redis handles used across the app

require 'erb'
redis_config = YAML.unsafe_load(ERB.new(File.read(Rails.root.join("config/redis.yml").to_s)).result)
config = redis_config["main"][Rails.env]
display_id_config = redis_config["display_id"][Rails.env]

$redis_namespace = config["namespace"]
connection_config = {host: config["host"], port: config["port"]}
# parallel_tests: use per-worker Redis DB for isolation (db key set in redis.yml via TEST_ENV_NUMBER)
connection_config[:db] = config["db"] if config["db"]
connection_config[:password] = config["password"] unless Rails.env.development? || Rails.env.test?
$redis_tickets_conn = Redis.new(connection_config)
$redis_reports_conn = Redis.new(connection_config)
$redis_integrations_conn = Redis.new(connection_config)
$redis_portal_conn = Redis.new(connection_config)
$redis_others_conn = Redis.new(connection_config)
$timemachine_redis_conn = Redis.new(connection_config)
Redis.current = Redis.new(connection_config)

display_id_connection_config = {host: display_id_config["host"], port: display_id_config["port"]}
# parallel_tests: use per-worker Redis DB for isolation
display_id_connection_config[:db] = display_id_config["db"] if display_id_config["db"]
display_id_connection_config[:password] = display_id_config["password"] unless Rails.env.development? || Rails.env.test?
$redis_alerts_conn = Redis.new(display_id_connection_config)
$redis_display_id_conn = Redis.new(display_id_connection_config)
$redis_service_conn = Redis.new(display_id_connection_config)

# For logging redis performance timings
TimeBandits.add ::TimeBandits::TimeConsumers::Redis

$redis_tickets = Redis::Namespace.new(config["namespace"], redis: $redis_tickets_conn, warning: true)
$redis_reports = Redis::Namespace.new(config["namespace"], redis: $redis_reports_conn, warning: true)
$redis_integrations = Redis::Namespace.new(config["namespace"], redis: $redis_integrations_conn, warning: true)
$redis_portal = Redis::Namespace.new(config["namespace"], redis: $redis_portal_conn, warning: true)
$redis_others = Redis::Namespace.new(config["namespace"], redis: $redis_others_conn, warning: true)
$redis_alerts = Redis::Namespace.new(display_id_config["namespace"], redis: $redis_alerts_conn, warning: true)
$redis_display_id = Redis::Namespace.new(display_id_config["namespace"], redis: $redis_display_id_conn, warning: true)
$redis_mkp = Redis.new(connection_config.merge({timeout: 5}))
$redis_service = Redis::Namespace.new(display_id_config["namespace"], redis: $redis_service_conn, warning: true)

RedisDisplayId.configure { |config| config.redis_store = $redis_display_id  }

# Disabled updating redis routes.
# routes_config = YAML::load_file(File.join(Rails.root, 'config', 'redis_routes.yml'))[Rails.env]
# $redis_routes_conn = Redis.new(:host => routes_config["host"], :port => routes_config["port"])
# $redis_routes = Redis::Namespace.new(config["namespace"], :redis => $redis_routes_conn, :warning => true)

# Will be taken up along with rate limiting - Tholkappiyan
rate_limit = redis_config["rate_limit"][Rails.env]
rate_limit_config = {host: rate_limit["host"], port: rate_limit["port"]}
# parallel_tests: use per-worker Redis DB for isolation
rate_limit_config[:db] = rate_limit["db"] if rate_limit["db"]
rate_limit_config[:password] = rate_limit["password"] unless Rails.env.development? || Rails.env.test?
$spam_watcher = Redis.new(rate_limit_config)
$rate_limit = Redis.new(rate_limit_config) # Used by fd_api_throttler.

$redis_other_regions = {}
if redis_config['other_regions']
  redis_config['other_regions'].each do |region, config|
    namespace = config.delete('namespace')
    regional_redis_conn = Redis.new(config.merge({timeout: 0.5}))
    $redis_other_regions[region.to_sym] = Redis::Namespace.new(namespace, redis: regional_redis_conn, warning: true)
  end
end
# rubocop:enable Style/GlobalVars, Cop/CopDisableFinder

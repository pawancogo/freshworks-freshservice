# frozen_string_literal: true
Rails.application.reloader.to_prepare do
InfraAlertProcessor.configure do |config|
  config.db_config = YAML::load_file(File.join(Rails.root, 'config', 'database.yml'))[Rails.env]["shards"].deep_symbolize_keys!
  config.token = AppConfig['infra_alerts_token']
  config.memcached_config[:servers] = ::MEMCACHE_SERVERS
  config.redis_connection = $redis_others
  config.db_config[:bottleneck_key] = Redis::RedisKeys::DB_BOTTLENECK_KEY
end
InfraAlertProcessor::AlertsController.include AdminControllerMethods

# In infra_alerts_processor gem, we are enqueueing job for processing infra alert received
# That will skip all our sidekiq middlewares, so we're patching that logic alone to enqueue
# from our application perspective so that the middlewares are included.
module InfraAlertProcessor
  class AlertsController < ApplicationController
    private
    def enqueue_processing_job(args)
      GlobalSidekiqWorker.enqueue(InfraAlertProcessor::AlertProcessor, args)
    end
  end
end
end

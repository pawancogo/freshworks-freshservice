# frozen_string_literal: true
Rails.application.config.after_initialize do
  TIMEMACHINE_CONFIG = YAML::load_file(Rails.root.join('config/timemachine.yml'))[Rails.env].with_indifferent_access

  Timemachine::Restore::Configuration.configure do |config|
    config.service_name = :freshservice
    config.auth_token = AuthHelper.get_service_secret(:timemachine)
    config.base_controller = TimemachineController
    config.sidekiq = ::GlobalSidekiqWorker
    config.cache_client = :memcached
    config.redis_client = -> { $timemachine_redis_conn }
    config.memcached_client = -> { $memcache_timemachine }
    config.post_processors = {
      default: [
        ->(item) { item.try(:account).make_current },
        ->(item) { item.try(:workspace).try(:make_current) },
        ->(item) { item.try(:account).system_user_from_cache.make_current },
        ->(item) { item.respond_to?(:push_to_central_v2) && item.push_to_central_v2 },
        ->(item) { item.respond_to?(:send_to_esv2) && item.send_to_esv2 }
      ],
      custom: {
        'User' => [
          ->(item) { item.respond_to?(:push_to_freshid) && item.push_to_freshid }
        ]
      }
    }
    config.refresh_methods = {
      'Helpdesk::Ticket' => {
        association_methods: {
          workspace: [
            :clear_ticket_fields_from_cache,
            :clear_all_ticket_fields_from_cache,
            :clear_ticket_multi_select_fields_from_cache
          ],
          'workspace.ticket_fields' => [:reload],
          account: [
            :clear_ticket_fields_from_cache,
            :clear_all_ticket_custom_fields
          ]
        }
      }
    }
    config.aws_s3_client = CloudAdapter::Storage.get_client(S3_CONFIG[:region])
    begin
      db_config_path = Rails.root.join('config/database.yml')
      if File.exist?(db_config_path)
        config.database_config = YAML.load_file(db_config_path).with_indifferent_access[Rails.env][:shards]
      else
        Rails.logger.warn "Timemachine: database.yml not found at #{db_config_path}, database_config will be nil"
        config.database_config = nil
      end
    rescue => e
      Rails.logger.error "Timemachine: Failed to load database config: #{e.message}"
      config.database_config = nil
    end
    config.shard_name_by_account_id = ->(account_id) {
      unless account_id
        Rails.logger.error 'Timemachine: No account_id available in resync query'
        return nil
      end

      shard_mapping = ShardMapping.fetch_by_account_id(account_id)
      if shard_mapping
        shard_mapping.shard_name
      else
        Rails.logger.error "Timemachine: No shard mapping found for account_id: #{account_id}"
        nil
      end
    }
  end
end

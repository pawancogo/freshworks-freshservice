# frozen_string_literal: true

class DomainMappingSync < BaseWorker
  sidekiq_options queue: :dm_sync

  def perform(args)
    sync_variables = setup_sync_variables(args)

    return if handle_verification(args, sync_variables[:sync_key])

    publish_sync_message(args, sync_variables)
  end

  private

  def setup_sync_variables(args)
    region = args[:to_region]
    current_region = PodConfig['pod_short_name']
    domain_to_update = args[:domain_to_update]

    sync_key = Redis::RedisKeys::DOMAIN_MAPPING_SYNC % {
      from_region: current_region,
      to_region: region,
      domain: domain_to_update
    }

    {
      region: region,
      current_region: current_region,
      domain_to_update: domain_to_update,
      sync_key: sync_key,
      redis_conn: $redis_other_regions[region.to_sym],
      channel: Redis::RedisKeys::DOMAIN_SYNC_CHANNEL,
      domain_redis_set: Redis::RedisKeys::DOMAIN_MAPPINGS
    }
  end

  def handle_verification(args, sync_key)
    return false unless args[:verification]

    synced = BaseRedis.get_key(sync_key) == '1'
    BaseRedis.remove_key(sync_key) and return true if synced

    false
  end

  def publish_sync_message(args, sync_variables)
    BaseRedis.set_key(sync_variables[:sync_key], 0) unless args[:verification]

    message_json = prepare_message_json(args[:message], sync_variables)

    begin
      sync_variables[:redis_conn].publish(sync_variables[:channel], message_json)
      Rails.logger.info("Publishing message to channel: #{sync_variables[:channel]}, message: #{message_json.inspect}")
    rescue => e
      handle_publish_error(e, sync_variables)
    ensure
      schedule_verification(args)
    end
  end

  def prepare_message_json(message, sync_variables)
    message.merge!({
      key: sync_variables[:sync_key],
      set: sync_variables[:domain_redis_set]
    }).to_json
  end

  def handle_publish_error(error, sync_variables)
    error_message = "Error while syncing domain, from: #{sync_variables[:current_region]}, " \
                   "to: #{sync_variables[:region]}, domain: #{sync_variables[:domain_to_update]}"
    Rails.logger.error("#{error_message}: \n#{error.message}\n#{error.backtrace.join("\n")}")
    NewRelic::Agent.notice_error(error, {description: error_message})
  end

  def schedule_verification(args)
    args[:verification] = true
    GlobalSidekiqWorker.enqueue_in(DomainMapping::SYNC_VERIFICATION_TIME, DomainMappingSync, args) unless EnvHelper.ci?
  end
end

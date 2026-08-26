# frozen_string_literal: true
module Software::SaasPoller
  extend ActiveSupport::Concern
  include Itil::OthersRedis

  QUEUE_ATTRIBUTES_LIST = %w(ApproximateNumberOfMessages)
  META_ATTRIBUTES_LIST = %w(AccountID PayloadType CorrelationId TransactionId PayloadId TraceId IsHagridEnabled)
  MAX_NUM_OF_POLLERS = 5
  MSGS_PER_POLLER = 400.to_f

  private

  def queue_attributes
    begin
      saas_queue = CloudAdapter::Sqs.new(queue_name: SQS[:saas_discovery_queue])
      saas_queue.queue_attributes(attribute_names: QUEUE_ATTRIBUTES_LIST)
    rescue => e
      Rails.logger.error("SaaS Poller: Error: Failed while fetching queue attributes - #{e.message}")
      raise e # To kill the worker
    end
  end

  def pollers_count
    res = get_others_redis_scard(Redis::RedisKeys::SAAS_DATA_POLLERS_REGISTER)
    Rails.logger.info("SaaS Poller: register count : #{res}")
    res.to_i
  end

  def register_poller(pid)
    res = get_others_redis_sadd(Redis::RedisKeys::SAAS_DATA_POLLERS_REGISTER, pid)
    Rails.logger.info("SaaS Poller: register #{pid} : #{res}")
    res
  end

  def deregister_poller(pid)
    res = remove_other_smember(Redis::RedisKeys::SAAS_DATA_POLLERS_REGISTER, pid)
    Rails.logger.info("SaaS Poller: deregister #{pid} : #{res}")
    res
  end
end

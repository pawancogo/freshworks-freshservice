# frozen_string_literal: true
module Asset::CloudPoller
  include Asset::SqsPollerRegistry

  QUEUE_ATTRIBUTES_LIST = %w(ApproximateNumberOfMessages)
  META_ATTRIBUTES_LIST = %w(S3_FILE_PATH IS_CLOUD_DISCOVERY_MESSAGE)
  MSGS_PER_POLLER = 10000.to_f
  MAX_NUM_OF_POLLERS = 10

  private

  def queue_attributes
    queue_attribs(SQS[:cloud_discovery_queue], QUEUE_ATTRIBUTES_LIST)
  end

  def pollers_count
    poller_nos(Redis::RedisKeys::CLOUD_DATA_POLLERS_REGISTER)
  end

  def register_poller(pid)
    reg_poller(pid, Redis::RedisKeys::CLOUD_DATA_POLLERS_REGISTER)
  end

  def deregister_poller(pid)
    dereg_poller(pid, Redis::RedisKeys::CLOUD_DATA_POLLERS_REGISTER)
  end
end

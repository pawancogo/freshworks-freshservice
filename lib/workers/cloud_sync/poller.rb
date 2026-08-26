# frozen_string_literal: true
module Workers
  module CloudSync
    module Poller
      include Asset::SqsPollerRegistry

      QUEUE_ATTRIBUTES_LIST = %w(ApproximateNumberOfMessages)
      META_ATTRIBUTES_LIST = %w(S3_FILE_PATH)
      MSGS_PER_POLLER = 1000.to_f
      MAX_NUM_OF_POLLERS = 5

      private

      def queue_attributes
        queue_attribs(SQS[:cloud_sync_queue], QUEUE_ATTRIBUTES_LIST)
      end

      def pollers_count
        poller_nos(Redis::RedisKeys::CLOUD_SYNC_DATA_POLLER_REGISTER)
      end

      def register_poller(pid)
        reg_poller(pid, Redis::RedisKeys::CLOUD_SYNC_DATA_POLLER_REGISTER)
      end

      def deregister_poller(pid)
        dereg_poller(pid, Redis::RedisKeys::CLOUD_SYNC_DATA_POLLER_REGISTER)
      end
    end
  end
end

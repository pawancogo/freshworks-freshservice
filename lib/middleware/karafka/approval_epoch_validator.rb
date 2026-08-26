# frozen_string_literal: true
module Middleware
  module Karafka
    class ApprovalEpochValidator
      def initialize(message)
        @message = message
        @account_id = message.payload.dig('data', 'account_id')
      end

      def call
        payload_type = @message.payload.dig('data', 'payload_type')
        if epoch_validation_required?(payload_type)
          action_epoch = @message.payload.dig('data', 'payload', 'action_epoch')
          redis_key = generate_redis_key(@message)
          if BaseRedis.key_exists?(redis_key)
            old_epoch = BaseRedis.get_key(redis_key)
            if old_message?(action_epoch, old_epoch)
              Rails.logger.info("ApprovalEpochValidator skipped - redis_key: #{redis_key}, old_epoch: #{old_epoch}, current_epoch: #{action_epoch}")
              return
            end
          end
          BaseRedis.set_key_and_expiry(redis_key, action_epoch, 300)
        end
        yield if block_given?
      end

      def epoch_validation_required?(payload_type)
        ::Karafka::Approval::Constants::APPROVAL_SET_PAYLOAD_TYPES.include?(payload_type)
      end

      def old_message?(new_epoch, old_epoch)
        new_epoch.to_f < old_epoch.to_f
      end

      def generate_redis_key(message)
        topic = message.metadata.topic
        approvable_type = message.payload.dig('data', 'payload', 'associations', 'approval_chain', 'approvable_type')
        approvable_id = message.payload.dig('data', 'payload', 'associations', 'approval_chain', 'approvable_id')
        if Account.current.parallel_approvals?
          approval_set_id = message.payload.dig('data', 'payload', 'model_properties', 'id')
          Redis::RedisKeys::APPROVAL_EPOCH_SYNC_WITH_SET_ID % { account_id: @account_id, topic: topic, approvable_type: approvable_type.demodulize.downcase, approvable_id: approvable_id, approval_set_id: approval_set_id }
        else
          Redis::RedisKeys::APPROVAL_EPOCH_SYNC % { account_id: @account_id, topic: topic, approvable_type: approvable_type.demodulize.downcase, approvable_id: approvable_id }
        end
      end
    end
  end
end

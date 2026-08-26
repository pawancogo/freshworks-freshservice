# frozen_string_literal: true

module Shoryuken
  class LoadBalancedWorker
    def self.enqueue(msg)
      # handling slow queue - enqueue to slow queue sqs directly
      queue_name_for_process = msg['ori_que'] ? msg['ori_que'] : msg['queue']
      $sidekiq_backup_slow.send_message(message_body: msg) and return if SidekiqBlacklist.slow_queue?(msg['queue'], queue_name_for_process)

      worker = "Shoryuken::#{klass(msg)}Worker".constantize
      msg['at_0'] ? worker.perform_in(msg['at_0'], msg) : worker.perform_async(msg)
    end

    private

    def self.klass(msg)
      klass = 'Trial'
      return 'Global' if msg["args"].first['skip_shard'] || Account.current.nil?

      subscription = Account.current.subscription_from_cache
      if subscription.free?
        klass = 'Free'
      elsif subscription.active? && SubscriptionPlan::SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE.key?(subscription.subscription_plan_id)
        klass = SubscriptionPlan::SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE[subscription.subscription_plan_id].to_s.capitalize
      end
      return klass
    end
  end
end

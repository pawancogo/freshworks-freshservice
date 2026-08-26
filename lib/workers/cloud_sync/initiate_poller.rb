# frozen_string_literal: true
module Workers
  module CloudSync
    class InitiatePoller < BaseWorker
      sidekiq_options queue: :cloud_sync_data_poller
      include Workers::CloudSync::Poller

      def perform(_args)

        message_count = queue_attributes['ApproximateNumberOfMessages'].to_i
        running_pollers = pollers_count

        required_pollers = [(message_count.to_f / MSGS_PER_POLLER).ceil, MAX_NUM_OF_POLLERS].min
        new_pollers_to_spawn = required_pollers - running_pollers

        log_polling_decision(message_count, running_pollers, required_pollers, new_pollers_to_spawn)

        return if new_pollers_to_spawn <= 0
        Rails.logger.info "Workers::Cloud_Sync::InitiatePoller has been triggered"
        new_pollers_to_spawn.times do
          GlobalSidekiqWorker.enqueue(
            Workers::CloudSync::DataPoller,
            {}
          )
        end
      end

      private

      def log_polling_decision(total_msgs, running, required, to_spawn)
        Rails.logger.info(
          "cloud_sync_data_poller | Cloud poller stats: " \
          "{total_msgs: #{total_msgs}, running_pollers: #{running}, " \
          "required_pollers: #{required}, new_pollers_to_spawn: #{to_spawn}}"
        )
      end
    end
  end
end

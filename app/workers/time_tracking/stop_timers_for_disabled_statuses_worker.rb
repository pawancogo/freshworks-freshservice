# frozen_string_literal: true

module TimeTracking
  class StopTimersForDisabledStatusesWorker < BaseWorker
    include TimeTracking::Actions::TimeEntryActions

    sidekiq_options queue: :time_tracking_config_updates

    BATCH_SIZE = 500

    def perform(args)
      args = args.deep_symbolize_keys
      set_current_user(args)

      stop_timers_for_items(args)
    rescue => e
      Rails.logger.error("StopTimersForDisabledStatusesWorker failed: #{e.message}\n#{e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e)
    end

    private

    def stop_timers_for_items(args)
      model_class = get_model_class(args[:module_name])
      return unless model_class

      total_count = 0

      execute_on_db do
        model_class
          .where(status: args[:status_ids], account_id: Account.current.id)
          .select(:id, :display_id)
          .find_in_batches(batch_size: BATCH_SIZE) do |batch|
            item_ids = batch.map(&:display_id)
            stop_timers_for_parent_workables(item_ids, model_class.name)
            total_count += item_ids.size
          end
      end

      Rails.logger.info("Stopped timers for #{total_count} #{model_class.name} items") if total_count > 0
    end

    def get_model_class(module_name)
      class_name = Itil::TimeSheet::MODULE_HASH[module_name.to_sym]
      return nil unless class_name

      class_name.constantize
    rescue => e
      Rails.logger.error("Failed to constantize class for module #{module_name}: #{e.message}")
      nil
    end
  end
end

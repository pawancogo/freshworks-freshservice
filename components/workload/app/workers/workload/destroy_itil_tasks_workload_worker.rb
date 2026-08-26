# frozen_string_literal: true

module Workload
  class DestroyItilTasksWorkloadWorker < BaseWorker
    sidekiq_options queue: :construct_resource_calendar

    include Workload::Constants
    include Workload::WlmEntityHelper

    def perform(args)
      begin
        @account = Account.current
        initialize_entity(args)
        return unless @entity.present? && @entity.deleted
        itil_tasks = @entity.itil_tasks
        Rails.logger.info "DestroyItilTasksWorkloadWorker :: tasks count:: #{itil_tasks.count}" if itil_tasks.present?
        itil_tasks.find_in_batches(batch_size: 10) do |it_tasks|
          ResourceCalendar.where(entity_id: it_tasks.map(&:id), entity_type: WLM_ENTITY_TYPE_CLASS_MAP[:Task]).delete_all
        end
      rescue => e
        Rails.logger.error "Error while destroying resource calendar data for itil tasks of wlm entity - entity_type: #{@entity_type}, id: #{@entity_id} - #{e.inspect}"
      end
    end
  end
end

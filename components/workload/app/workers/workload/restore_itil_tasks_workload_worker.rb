# frozen_string_literal: true

module Workload
  class RestoreItilTasksWorkloadWorker < BaseWorker
    sidekiq_options queue: :construct_resource_calendar

    include Workload::Constants
    include Workload::WlmEntityHelper

    def perform(args)
      begin
        @account = Account.current
        initialize_entity(args)
        return if @entity.blank? || @entity.deleted
        it_tasks = @entity.itil_tasks.where.not(owner_id: nil).where('planned_start_date IS NOT NULL OR planned_end_date IS NOT NULL')
        return if it_tasks.blank?
        Rails.logger.info "RestoreItilTasksWorkloadWorker :: tasks count:: #{it_tasks.count}"
        it_tasks.each do |it_task|
          it_task.sync_wlm = true
          it_task.send(:create_workload_data)
        end
      rescue => e
        Rails.logger.error "Error while restoring resource calendar data for itil tasks of wlm entity - entity_type: #{@entity_type}, id: #{@entity_id} - #{e.inspect}"
      end
    end
  end
end

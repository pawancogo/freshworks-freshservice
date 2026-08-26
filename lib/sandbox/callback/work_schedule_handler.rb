# frozen_string_literal: true
module Sandbox
  module Callback
    class WorkScheduleHandler
      include Sandbox::Utils

      WORK_SCHEDULE_MODEL = 'WorkSchedule'.freeze

      def perform_pre_sync_callbacks(data, import_mapper_info)
        @import_mapper_info = import_mapper_info
        @id, @operation, _field_data = get_callback_hash(data, WORK_SCHEDULE_MODEL)
      end

      def perform_post_sync_callbacks
        work_schedule.trigger_callbacks
      end

      private

      def work_schedule
        scoper.find_by(id: work_schedule_id)
      end

      def scoper
        Account.current.work_schedules
      end

      def work_schedule_id
        @import_mapper_info.dig(WORK_SCHEDULE_MODEL.to_sym, @id)
      end
    end
  end
end

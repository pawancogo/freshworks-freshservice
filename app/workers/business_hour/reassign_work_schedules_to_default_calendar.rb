# frozen_string_literal: true
module BusinessHour
  class ReassignWorkSchedulesToDefaultCalendar < BaseWorker
    sidekiq_options queue: :agent_availability_update, retry: 1

    def perform(args)
      begin
        Workschedule::ReassignToDefaultCalendar.new(business_calendar_id: args[:business_calendar_id]).call
      rescue => e
        Rails.logger.tagged("WorkscheduleCalendarUpdate - #{Account.current.id}") { Rails.logger.error("Error while updating work schedules to default calendar: -  #{e.message} \n #{e.backtrace.join("\n")}") }
        raise e
      end
    end
  end
end

# frozen_string_literal: true
class SyncWorkSchedulesWithDefaultCalendar < BaseWorker
  sidekiq_options queue: :signup, retry: 1

  def perform(_args)
    ServiceObjects::WorkSchedule::AssignDefaultCalendar.new().perform
  end
end

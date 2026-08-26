# frozen_string_literal: true

class MultipleBusinessHoursFeature < Features::Feature
  include ::ModelUtilitiesConcerns::ValidationErrors
  after_commit :apply_default_calendar, on: :destroy

  private

  def apply_default_calendar
    SidekiqWorker.enqueue(SyncWorkSchedulesWithDefaultCalendar, {})
  end
end

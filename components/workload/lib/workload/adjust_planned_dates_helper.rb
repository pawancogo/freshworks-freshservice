# frozen_string_literal: true

module Workload
  module AdjustPlannedDatesHelper
    private

    def change_planned_dates
      return if planned_end_date_in_past?

      closed_time = Time.zone.now
      closed_time = closed_time - closed_time.sec
      self.planned_end_date = closed_time
      self.planned_start_date = planned_end_date - 15.minutes if planned_start_date.blank? || planned_start_date >= planned_end_date
    end

    def planned_end_date_in_past?
      planned_end_date.present? && (planned_end_date < Time.zone.now)
    end
  end
end

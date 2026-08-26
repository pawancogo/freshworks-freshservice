# frozen_string_literal: true

module TimeEntryPlaceholdersHelper
  def total_billable_hrs
    total_seconds = Account.current.advanced_time_tracking? ? actual_source.tt_total_billable_hrs : actual_source.time_sheets.sum { |x| (x.billable && !x.timer_running) ? x.time_spent : 0 }
    total_mins_in_decimal(total_seconds / 60)
  end

  def total_non_billable_hrs
    total_seconds = Account.current.advanced_time_tracking? ? actual_source.tt_total_non_billable_hrs : actual_source.time_sheets.sum { |x| (!x.billable && !x.timer_running) ? x.time_spent : 0 }
    total_mins_in_decimal(total_seconds / 60)
  end

  private

  def total_mins_in_decimal(minutes)
    minutes / 60 + ((minutes % 60) / 60.0).round(2)
  end
end

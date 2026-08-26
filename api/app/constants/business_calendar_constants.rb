# frozen_string_literal: true
module BusinessCalendarConstants # todo: move other constants in the model.
  ALLOWED_SCOPES = {
    account: :account
  }.deep_freeze

  ACCESSIBLE_ATTRIBUTES = [:name, :description, :time_zone, :holiday_data,
                           business_time_data: [
                             { working_hours: Array.new(7) { |i| [i.to_s, [:beginning_of_workday, :end_of_workday]] } },
                             :weekdays, :fullweek
                           ]].deep_freeze
  MAX_BH_LIMIT = 150

  MAX_DAYS = 7
end

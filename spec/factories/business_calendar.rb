# frozen_string_literal: true
FactoryBot.define do
  factory :business_calendars, class: BusinessCalendar do
    # Unique on account+workspace+name and api_name; name drives api_name.
    name { "BusinessCalendar-#{SecureRandom.hex(8)}" }
    description { Faker::Lorem.sentence(word_count: 3) }
    business_time_data { { working_hours: { 1 => { beginning_of_workday: "8:00 am", end_of_workday: "5:00 pm" }, 2 => { beginning_of_workday: "8:00 am", end_of_workday: "5:00 pm" }, 3 => { beginning_of_workday: "8:00 am", end_of_workday: "5:00 pm" }, 4 => { beginning_of_workday: "8:00 am", end_of_workday: "5:00 pm" }, 5 => { beginning_of_workday: "8:00 am", end_of_workday: "5:00 pm" } }, weekdays: [1, 2, 3, 4, 5], fullweek: false } }
    holiday_data { [["Jan 26", "Republic Day"], ["August 15", "Independence Day"]] }
    # Deterministic default; avoids flaky specs when an update expects saved_change_to_time_zone? (was .sample.name).
    time_zone { 'UTC' }
  end
end

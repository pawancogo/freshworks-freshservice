# frozen_string_literal: true
FactoryBot.define do
  factory :work_schedule, class: WorkSchedule do
    # Unique on (account_id, api_name); name drives api_name via ApiNameGenerator.
    name { "WorkSchedule-#{SecureRandom.hex(8)}" }
    description { 'Work Schedule Test' }
    business_calendar_id { Account.current.business_calendar.sample.id }
    is_default { false }
  end
end

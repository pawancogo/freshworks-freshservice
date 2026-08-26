# frozen_string_literal: true
FactoryBot.define do
  factory :business_calendar_policy, class: BusinessCalendarPolicy do
    # Sequence avoids duplicate (name, module_type, workspace_id) and derived api_name
    # collisions; Faker::Name.name alone fails ~100 batch populator examples intermittently.
    sequence(:name) { |n| "Business Calendar Policy #{n}" }
    description { 'Business Calendar Policy Test' }
    position { Account.current.business_calendar_policies.maximum(:position).to_i + 1 }
    data { { conditions: { all: [{ name: 'priority', value: '4', operator: 'is', evaluate_on: 'ticket' }] } } }
    module_type { 'ticket' }
    business_calendar_id { Account.current.business_calendar.sample.id }
  end

  factory :ticket_business_calendar_policies, parent: :business_calendar_policy do
    module_type { 'ticket' }
    business_calendar_id { BusinessCalendar.where(workspace_id: Workspace.current.display_id).sample&.id }
  end
end

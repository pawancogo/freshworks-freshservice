# frozen_string_literal: true
FactoryBot.define do
  factory :state_flows, class: StateMachine::StateFlow do
    name { (Faker::Lorem.characters(number: 30)).capitalize }
    description { (Faker::Lorem.characters(number: 30)).capitalize }
    condition_data { [] }
    state_list { [] }
    account_id { 1 }
  end

  factory :state_transitions, class: StateMachine::StateTransition do
   state_flow_id { 1 }
   from_state { 1 }
   to_state { 3 }
   entry_criteria { nil }
   action_data { nil }
   account_id { 1 }
   transition_name { nil }
   created_at { nil }
   updated_at { nil }
  end
end
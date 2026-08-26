# frozen_string_literal: true
FactoryBot.define do
  factory :it_task, class: 'Itil::ItTask' do
    title { 'Test Task' }
    description { 'Test Description' }
    owner_id { 1 }
    due_date { '2023-12-31T23:59:59Z' }
    status { 1 }
    stack_rank { 1 }
    taskable_type { 'Journey' }
    taskable_id { 1 }
  end
end

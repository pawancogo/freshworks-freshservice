# frozen_string_literal: true
FactoryBot.define do
  factory :task_form do
    service_form_id { 'form_123' }
    task_id { 1 }
    version { 1 }
  end
end

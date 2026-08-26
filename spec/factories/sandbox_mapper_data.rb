# frozen_string_literal: true

FactoryBot.define do
  factory :sandbox_mapper_data do
    sb_job_id { Faker::Number.number(digits: 10000) }
    account_id { 1 }
  end
end

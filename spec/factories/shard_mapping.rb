# frozen_string_literal: true

FactoryBot.define do
  factory :shard_mapping do
    sequence(:shard_name) { |n| "shard#{n}" }
    status { 200 }
    pod_info { 'poduseast1' }
    region { 'us-east-1' }
  end
end

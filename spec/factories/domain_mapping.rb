# frozen_string_literal: true

FactoryBot.define do
  factory :domain_mapping do
    sequence(:domain) { |n| "test#{Time.now.to_i}#{n}.com" }
    association :shard, factory: :shard_mapping
  end
end

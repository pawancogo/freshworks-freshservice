# frozen_string_literal: true
FactoryBot.define do
  factory :instance_service, class: InstanceService do
    sequence(:name) { |n| "instance_service_#{n}" }
    host_url { |params| params[:host_url] || Faker::Internet.url }
    primary_token { |params| params[:primary_token] || Faker::Alphanumeric.alphanumeric(number: 20) }
    secondary_token { |params| params[:secondary_token] || nil }
    verified { |params| params[:verified] || true }
    is_remote { |params| params[:is_remote] || true }
    last_error_msg { |params| params[:last_error_msg] || nil }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end

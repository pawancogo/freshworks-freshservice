# frozen_string_literal: true
FactoryBot.define do
  # High-range monotonic IDs for uniqueness on (source_account_id, cloned_account_id); avoids SecureRandom/random collisions in specs.
  sequence(:instance_management_unique_cloned_account_id, 2_980_000_000)

  factory :cloned_instance, class: InstanceManagement::ClonedInstance do
    name { "cloned_instance_#{SecureRandom.hex(3)}" }
    description { Faker::Lorem.sentence }
    clone_type { |params| params[:clone_type] || 'test_instance' }
    status { |params| params[:status] || 'completed' }
    source_account_id { |params| params[:source_account_id] || Account.current.id }
    parent_account_id { |params| params[:parent_account_id] || Account.current.id }
    cloned_account_id { |params| params[:cloned_account_id] || Account.current.id }
    created_by { |params| params[:created_by] || User.current&.id }
    updated_by { |params| params[:updated_by] || User.current&.id }
    last_sync_at { Time.zone.now }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end

# frozen_string_literal: true
module InstanceManagement
  class ClonedInstanceBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :name, :description, :clone_type, :status, :source_account_id, :last_sync_at, :created_at
      field(:created_by) { |tf| tf.create_user&.id }
      field :cloned_account_data, name: :cloned_account
      field :additional_data, name: :deletion_scheduled_at do |obj|
        fetch_deletion_date if  obj.additional_data&.dig('scheduled_for_deletion')
      end
    end

    view :public_index do
      include_view :associated_skeleton
    end

    view :public_show do
      field :id
      include_view :associated_skeleton
    end

    def self.fetch_deletion_date
      return Account.current.subscription.next_renewal_at.to_s if Account.current.cloned_instance.production?
      acc_id = Account.current.cloned_instance.parent_account_id
      Sharding.select_shard_of(acc_id) do
        Account.fetch_by_id(acc_id).subscription.next_renewal_at.to_s
      end
    end
  end
end

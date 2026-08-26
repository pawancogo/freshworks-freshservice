class OrgAccount < ActiveRecord::Base
  not_sharded

  belongs_to :org, class_name: 'Organisation', foreign_key: :org_id, inverse_of: :org_accounts

  after_destroy :delete_orphan_organisation

  after_commit :update_org_id_to_service_bot_consumers, on: [:create, :update], unless: -> { Account.current&.new_signup? }

  private

    def delete_orphan_organisation
      Organisation.find_by(id: org_id).destroy unless OrgAccount.where(org_id: org_id).exists?
    end

    def update_org_id_to_service_bot_consumers
      Sharding.select_shard_of(account_id) do
        return unless Account.fetch_by_id(account_id).installed_app_data(:service_bot_slack)
        SidekiqWorker.enqueue(ServiceBot::PublishToConsumers, consumers: ['freshchannel_org_update'], account_id: account_id, channel_type: :slack)
      end
    end
end

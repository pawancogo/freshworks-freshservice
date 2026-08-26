class UpdateSoftDeletedSandboxAccountState < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    InstanceManagement::ClonedInstance.where(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).find_in_batches(batch_size: 300) do |cloned_instances|
      cloned_instances.each do |cloned_instance|
        account_id = cloned_instance.cloned_account_id
        begin
          Sharding.select_shard_of(account_id) do
            begin
              account = Account.find(account_id).make_current
              account.subscription.update({ state: Billing::Constants::SUSPENDED }) if account.subscription_from_cache.state != Billing::Constants::SUSPENDED && account.subscription_from_cache.present?
            rescue => e
              Rails.logger.info("[Cloned Instance Account State Migration failed]: Account: #{account.id}, Error: #{e.backtrace}")
            ensure
              Account.reset_current
            end
            Rails.logger.info("[Cloned Instance Account State Migration Success]: Account: #{account.id}")
          end
        rescue => e
          Rails.logger.info("[Cloned Instance account not found]: Account: #{account_id}, Error: #{e.message}")
        end
      end
    end
  end
end
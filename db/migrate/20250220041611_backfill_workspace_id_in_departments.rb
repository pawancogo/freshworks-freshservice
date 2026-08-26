class BackfillWorkspaceIdInDepartments < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          begin
            Itil::Department.where(account_id: account.id, workspace_id: nil).in_batches(of: 500) do |batch|
              batch.update_all(workspace_id: 1)
            end
            Rails.logger.info("Updated records for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to update records for accountId #{account.id}")
          end
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          begin
            Itil::Department.where(account_id: account.id, workspace_id: 1).in_batches(of: 500) do |batch|
              batch.update_all(workspace_id: nil)
            end
            Rails.logger.info("Updated records for accountId #{account.id}")
          rescue => e
            Rails.logger.error("Failed to update records for accountId #{account.id}")
          end
        end
      end
    end
  end
end

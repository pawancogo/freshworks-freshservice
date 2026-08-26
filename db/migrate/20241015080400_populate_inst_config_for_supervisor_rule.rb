class PopulateInstConfigForSupervisorRule < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    Sharding.run_on_all_shards do |_shard|
      AccountIterator.each do |account|
        begin
          account.make_current
          account.workspaces.each do |workspace|
            workspace.make_current
            module_handler = ::InstanceManagement::Core::ModuleFactory.get_handler('SupervisorRuleConfiguration')
            module_handler.safe_send(:populate_all_configuration)
            module_handler.safe_send(:populate_dependencies)
          end
        rescue => e
          Rails.logger.info("IC up migration failed for module_type:: SupervisorRuleConfiguration with exception #{e.message} backtrace #{e.backtrace.join("\n")}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |_shard|
      AccountIterator.each do |account|
        begin
          InstanceManagement::InstanceConfiguration.where(account_id: account.id, module_type: 'SupervisorRuleConfiguration').delete_all
        rescue => e
          Rails.logger.info("IC down migration failed for module_type:: SupervisorRuleConfiguration with exception #{e.message} backtrace #{e.backtrace.join("\n")}")
        end
      end
    end
  end
end

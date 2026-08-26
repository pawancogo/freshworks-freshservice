class UpdateNestedTicketFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :account_additional_settings, conditions: "(NOT account_additional_settings.flags like '%esm_enhancements%')") do |account|
        begin
          ticket_nested_fields = Helpdesk::NestedTicketField.unscope(where: :state).where(workspace_id: nil, account_id: account.id)
          ticket_nested_fields.update_all_in_batches({workspace_id: Workspace.primary_workspace_display_id})
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :account_additional_settings, conditions: "(NOT account_additional_settings.flags like '%esm_enhancements%')") do |account|
        begin
          ticket_nested_fields = Helpdesk::NestedTicketField.unscope(where: :state).where(workspace_id: Workspace.primary_workspace_display_id, account_id: account.id)
          ticket_nested_fields.update_all_in_batches({workspace_id: nil})
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end
end

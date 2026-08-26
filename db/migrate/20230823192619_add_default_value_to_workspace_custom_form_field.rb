# frozen_string_literal: true

class AddDefaultValueToWorkspaceCustomFormField < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      begin
        workspace_fields = Itil::CustomFormField.where(field_type: 'default_workspace')
        workspace_fields.update_all_in_batches({workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      rescue => e
        Rails.logger.info("AddDefaultValueToWorkspaceCustomFormField - Failed for account - #{Account.current.id}, message - #{e.message}")
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      begin
        workspace_fields = Itil::CustomFormField.where(field_type: 'default_workspace')
        workspace_fields.update_all_in_batches({workspace_id: nil })
      rescue => e
        Rails.logger.info("AddDefaultValueToWorkspaceCustomFormField - Failed for account - #{Account.current.id}, message - #{e.message}")
      end
    end
  end
end

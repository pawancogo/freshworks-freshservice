# frozen_string_literal: true

class AddColumnNameToCustomPlanningFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(batch_size: 200, joins: [:features, :subscription], conditions: ['features.type = ? AND subscriptions.state NOT IN (?)', 'ItilModulesFeature', ['suspended']]) do |account|
        account.workspaces.each do |ws|
          begin
            ws.make_current
            ws.change_custom_planning_fields.where(workspace_id: ws.display_id).each do |cpf| # workspace_id condition is added to make sure global fields are not listed in ws level.
              cpf.set_column_name
              cpf.update_columns(column_name: cpf.column_name)
            end
          rescue => e
            Rails.logger.info("[CPF Migration failed]: Account: #{account.id}, Error: #{e.backtrace}")
          ensure
            Workspace.current.clear_change_planning_fields_from_cache   
            Workspace.reset_current
          end
        end
        account.clear_change_planning_fields_from_cache
        Rails.logger.info("[CPF Migration Success]: Account: #{account.id}")
      end
      Rails.logger.info "****completed for shard: #{shard}****"
    end
  end
end

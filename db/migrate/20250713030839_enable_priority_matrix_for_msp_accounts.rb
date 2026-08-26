class EnablePriorityMatrixForMspAccounts < ActiveRecord::Migration[6.1]
  shard :all

  def self.up
    Account.msp.find_each do |account|
      begin
        account.make_current
        unless account.features?(:priority_matrix)
          # seed the entry in the priority matrix table
          seed_priority_matrix_in_global(account)
          seed_priority_matrix_in_workspaces(account)
          account.add_feature(:priority_matrix)
        end
      rescue => e
        Rails.logger.error("Error enabling priority matrix for account #{account.id}: #{e.message} : #{e.backtrace.join("\n")}")
      end
    end
  end

  def self.down
    Account.msp.find_each do |account|
      account.remove_feature(:priority_matrix)
    end
  end

  private

  def self.seed_priority_matrix_in_global(account)
    unless account.global_workspace_from_cache.priority_matrix_values_from_cache
      account.global_workspace_from_cache.make_current
      Seeds::FixtureHandler.seed(:account, %w[priority_matrix])
      clear_cache(account.id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  def self.seed_priority_matrix_in_workspaces(account)
    account.workspaces_from_cache.each do |workspace|
      next if workspace.global?
      workspace.make_current
      priority_matrix = workspace.priority_matrix_values_from_cache
      unless priority_matrix.present?
        Seeds::FixtureHandler.seed(:workspace, ['priority_matrix'])
        clear_cache(account.id, workspace.id)
      else
        if priority_matrix.enabled
          priority_matrix.enabled = false
          priority_matrix.save!
        end
      end
    end
  end

  def self.clear_cache(account_id, workspace_id)
    key = MemcacheKeys.multi_key(:priority_matrix, account_id, workspace_id)
    MemcacheKeys.delete_from_cache(key)
  end

end


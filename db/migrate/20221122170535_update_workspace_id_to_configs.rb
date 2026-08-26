class UpdateWorkspaceIdToConfigs < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    AccountIterator.each do |account|
      begin
        account.configs.where(config_type: Config::TYPES[:alert_management]).update_all(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      rescue => e
        Rails.logger.error "Error for account: #{account.id}, message: #{e.message}"
      end
    end
  end

  def self.down
    AccountIterator.each do |account|
      begin
        account.configs(config_type: Config::TYPES[:alert_management]).update_all(workspace_id: nil)
      rescue => e
        Rails.logger.error "Error for account: #{account.id}, message: #{e.message}"
      end
    end
  end
end

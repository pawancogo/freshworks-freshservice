class UpdateWorkspaceDeletionEmailTemplate < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          account.email_notifications.find_by({notification_type: EmailNotification::WORKSPACE_DELETED, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})&.update(agent_subject_template: 'Workspace deleted in {{service_desk_name}}')
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          account.email_notifications.find_by({notification_type: EmailNotification::WORKSPACE_DELETED, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})&.update(agent_subject_template: 'Workspace Deleted in {{service_desk_name}}')
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end
end

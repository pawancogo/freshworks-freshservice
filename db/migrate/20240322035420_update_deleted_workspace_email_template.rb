class UpdateDeletedWorkspaceEmailTemplate < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          account.make_current
          notification = account.email_notifications.find_by({notification_type: EmailNotification::WORKSPACE_DELETED, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
          if notification.present?
            notification.update(agent_template: "<p>Hi,<br /><br /> '{{workspace_name}}' workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable.<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
            Freshservice Customer Support</p>")
          end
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
          notification = account.email_notifications.find_by({notification_type: EmailNotification::WORKSPACE_DELETED, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
          if notification.present?
            notification.update(agent_template: '<p>Hi,<br /><br /> {{workspace_name}} workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
            Freshservice Customer Support</p>')
          end
        rescue => e
          Rails.logger.info("Failed for account - #{Account.current.id}, message - #{e.message}")
        end
      end
    end
  end
end
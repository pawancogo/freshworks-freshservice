class AddEmailNotificationForChangeWatcher < ActiveRecord::Migration[5.2]
  shard :none
  
  def self.up
    watcher_notifications = [
      {
        notification_type: Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this change<br><br><b>Change</b> : <a href="{{change.url}}">#{{change.id}} {{change.subject}}</a><br><b>Requester</b> : {{change.requester.name}} {{change.requester.email}}<br><br>---------- Change Description ----------<br><br>{{change.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this change</a><br><br></p>',
        agent_subject_template: " Added as Watcher [\#{{change.id}}] {{change.subject}} ",
        version: 2 
      },
      {
        notification_type: Itil::EmailNotification::CHANGE_REMOVED_AS_WATCHER,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following change<br><br><b>Change</b> : <a href="{{change.url}}">#{{change.id}} {{change.subject}}</a></p>',
        agent_subject_template: " Removed as Watcher [\#{{change.id}}] {{change.subject}} ",
        version: 2
      }
    ]
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        if account.esm_enhancements_enabled?
          account.workspaces.where.not(template_type: Workspace::WORKSPACE_DISPLAY_ID_ZERO).each do |workspace|
            begin
              workspace.make_current
              next if workspace.email_notifications.find_by_notification_type(Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER)
              watcher_notifications.each do |notification|
                workspace.email_notifications.create!(notification)
              end
            rescue => e
              puts "#{workspace.id} - #{e}"
            ensure
              Workspace.reset_current
            end
          end
        else
          next if account.email_notifications.find_by_notification_type(Itil::EmailNotification::CHANGE_REMOVED_AS_WATCHER)
          watcher_notifications.each do |notification|
            account.email_notifications.create!(notification)
          end
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        account.email_notifications.where(notification_type: Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER).destroy_all
        account.email_notifications.where(notification_type: Itil::EmailNotification::CHANGE_REMOVED_AS_WATCHER).destroy_all
      end
    end
  end
end

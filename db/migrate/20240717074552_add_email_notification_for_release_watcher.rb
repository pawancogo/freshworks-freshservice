class AddEmailNotificationForReleaseWatcher < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    watcher_notifications = [
      {
        notification_type: Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi {{watcher_name}},<br><br>{{agent_name}} has added you as a watcher of this release<br><br><b>Release</b> : <a href="{{release.url}}">#{{release.id}} {{release.subject}}</a><br><b>Requester</b> : {{release.requester.name}} {{release.requester.email}}<br><br>---------- Release Description ----------<br><br>{{release.description}}<br><br>---------- ---------- ---------<br><br><a href="{{unsubscribe_url}}">Stop watching this release</a><br><br></p>',
        agent_subject_template: " Added as Watcher [\#{{release.id}}] {{release.subject}} ",
        version: 2
      },
      {
        notification_type: Itil::EmailNotification::RELEASE_REMOVED_AS_WATCHER,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi {{watcher_name}},<br><br>You have been removed from watcher list on the following release<br><br><b>Release</b> : <a href="{{release.url}}">#{{release.id}} {{release.subject}}</a></p>',
        agent_subject_template: " Removed as Watcher [\#{{release.id}}] {{release.subject}} ",
        version: 2
      }
    ]
    AccountIterator.each do |account|
      account.workspaces.where.not(template_type: Workspace::WORKSPACE_DISPLAY_ID_ZERO).each do |workspace|
        begin
          workspace.make_current
          next if workspace.email_notifications.find_by_notification_type(Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER)
          watcher_notifications.each do |notification|
            workspace.email_notifications.create!(notification)
          end
        rescue => e
          puts "#{workspace.id} - #{e}"
        ensure
          Workspace.reset_current
        end
      end
    end
  end

  def self.down
    AccountIterator.each do |account|
      account.email_notifications.where(notification_type: Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER).destroy_all
      account.email_notifications.where(notification_type: Itil::EmailNotification::RELEASE_REMOVED_AS_WATCHER).destroy_all
    end
  end
end
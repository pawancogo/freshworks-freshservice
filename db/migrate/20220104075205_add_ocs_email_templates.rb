# frozen_string_literal: true
class AddOcsEmailTemplates < ActiveRecord::Migration[5.2]
  shard :all
  def self.up
    AccountIterator.each(:joins => :subscription, :conditions => ["subscriptions.state in (?)", ["active","trial"]]) do |account|
      next unless account.oncall_scheduling_enabled?
      SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['995_ocs_email_notifications.rb'])
    end
  end

  def self.down
    AccountIterator.each(:joins => :subscription, :conditions => ["subscriptions.state in (?)", ["active","trial"]]) do |account|
      Account.current.email_notifications
        .where(notification_type: Itil::EmailNotification::EMAIL_NOTIFICATION_RANGE[:oncall_scheduling])
        .destroy_all
    end
  end
end

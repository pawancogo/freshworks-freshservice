# frozen_string_literal: true

class AddOcsTimeBoundEmailTemplates < ActiveRecord::Migration[5.2]
  shard :all
  class << self
    def up
      template_list = templates
      AccountIterator.each(:joins => :subscription, :conditions => ["subscriptions.state in (?)", ["active","trial"]]) do |account|
        next unless account.oncall_scheduling_enabled?
        template_list.each do |template|
          EmailNotification.create(template)
        end
      end
    end

    def down
      AccountIterator.each(:joins => :subscription, :conditions => ["subscriptions.state in (?)", ["active","trial"]]) do |account|
        Account.current.email_notifications
          .where(notification_type: [1201, 1203])
          .destroy_all
      end
    end

    private

    def templates
       [
        {
          notification_type: Itil::EmailNotificationConstants::OCS_SHIFT_START_NOTIFICATION,
          requester_notification: false,
          agent_notification: true,
          agent_template: '<p><span>Hi,</span></p><p>This is a reminder to let you know that your on-call shift starts at: <b>{{oncall_schedule.shift.start_time}}</b> and extends till <b>{{oncall_schedule.shift.end_time}}</b>.<p> Please click <b><a href="{{oncall_schedule.calendar_url}}"></b>this</a> link to see the details.</p></p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
          agent_subject_template: 'On-call shift start notification',
          version: 2
        },
        {
          notification_type: Itil::EmailNotificationConstants::OCS_SHIFT_OVERRIDE_NOTIFICATION,
          requester_notification: false,
          agent_notification: true,
          agent_template: '<p><span>Hi,</span></p><p>This is to notify that you will be covering for the on-call shift starting at <b>{{oncall_schedule.shift.start_time}}</b> and and extending till <b> {{oncall_schedule.shift.end_time}} </b>on behalf of <b>{{oncall_schedule.shift.agent.name}}</b>.<p> Please click <b><a href="{{oncall_schedule.calendar_url}}"></b>this</a> link to see the details.</p></p><p>Regards,<br><b>{{service_desk_name}} </b></p>',
          agent_subject_template: 'Shift override has been scheduled',
          version: 2
        }
      ]
    end
  end
end

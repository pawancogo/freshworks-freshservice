module Scheduler  
  class ApprovalReminderNotification < BaseWorker
    include Itil::ApprovalReminderMethods
    sidekiq_options queue: :approval_reminder

    def perform(args)
      account = Account.current
      module_associations = {
        ticket: 'tickets',
        change: 'itil_changes',
        contractrenewal: 'renewals',
        onboardingrequest: 'employee_onboardings',
        offboardingrequest: 'offboarding_requests',
        postincidentreport: 'post_incident_reports',
        journeyrequestactivity: 'journey_request_activities'
      }
      mod = account.send("#{module_associations[args[:mod_type].to_sym]}").find_by(id: args[:mod_id])
      return unless mod && reminder_needed?(mod, false, { actor_id: args[:actor_id] })
      if [:onboardingrequest, :offboardingrequest].include? args[:mod_type].to_sym
        email_template = mod.email_form.email_template(args[:actor_id])
        notification_type = email_template[:notification_type] if email_template.present?
      else
        notification_type = Itil::EmailNotificationConstants::REMINDER_NOTIFICATION_BY_TYPE[args[:mod_type].to_sym]
      end
      interval = get_reminder_interval(notification_type, reminder_workspace_for(mod))
      send_notification_and_reschedule(mod, notification_type, interval, { actor_id: args[:actor_id]}) if interval
    end

    private

    def send_notification_and_reschedule(mod, notification_type, interval, options = {})
      send_reminder_notification(mod, options)
      SidekiqWorker.enqueue(Scheduler::ApprovalReminder, schedule_approval_args(mod, interval.to_i.hours.from_now, "ap_rem".freeze, options))
    end

    def send_reminder_notification(mod, options = {})
      if approval_module?(mod)
        notify_approval_members(mod)
      elsif onboarding_or_offboarding?(mod)
        mod.send_reminder(options[:actor_id])
      else
        mod.send_notification
      end
    end

    def approval_module?(mod)
      is_ticket_or_change?(mod) || post_incident_report?(mod) || journey_request_approval?(mod)
    end

    def notify_approval_members(mod)
      if Account.current.approvals_writes_to_service?
        result = ::Approval::ApprovalActionService.call(params: {}, parent_obj: mod, options: {client_type: :private}, action: :send_bulk_reminder)
        result.success?
      else
        mod.approvals.requested_approvals.each do |approval|
          # TODO: move reminder email content logic to model
          approval.update({ email_content: approval_email_content(approval), remainder: true })
        end
      end
    end

    def approval_email_content(approval)
      email = JSON.load(CloudAdapter::Storage.read(approval.file_name, S3_CONFIG[:bucket])) rescue {}
      (email['content'].nil? ? email['content'] : (email['content'] + email['dynamic_placeholder'].to_s))
    end
  end
end

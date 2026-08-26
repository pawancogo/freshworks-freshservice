# frozen_string_literal: true
module Admin
  class DkimConfigNotifier < ApplicationMailer
    include EmailHelper

    def send_notification_to_admins(dkim_config, agent)
      set_email_config
      headers = {
        subject: "SPF and DKIM authentication successful for #{dkim_config.email_domain}",
        from: Helpdesk::EMAIL[:from],
        to: Account.current.admin_task_agents.map(&:email),
        sent_on: Time.zone.now,
        'Reply-to' => Account.current.system_user_email,
        'Auto-Submitted' => 'auto-generated',
        'X-Auto-Response-Suppress' => 'DR, RN, OOF, AutoReply'
      }
      headers.merge!(make_header('Dkim Config Verification Instructions', dkim_config.account_id))
      @agent = agent
      @dkim_config = dkim_config
      mail(headers) do |part|
        part.html { render 'dkim_notifications' }
      end
    end
  end
end

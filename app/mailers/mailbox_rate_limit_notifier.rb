# frozen_string_literal: true
class MailboxRateLimitNotifier < ApplicationMailer
  include EmailHelper

  layout 'email_font'

  def send_mail(args = {})
    headers = {
      subject: 'Outgoing email limit reached on your default mailbox(es)',
      from: Helpdesk::EMAIL[:from],
      to: args[:to_emails],
      sent_on: Time.zone.now,
      'Reply-to' => '',
      'Auto-Submitted' => 'auto-generated',
      'X-Auto-Response-Suppress' => 'DR, RN, OOF, AutoReply'
    }
    headers.merge!(make_header('Mailbox Rate Limit Notification', -1, INTERNAL))
    @account_name = args[:account_name]
    mail(headers) do |part|
      part.html { render 'rate_limit_reached' }
    end
  end
end

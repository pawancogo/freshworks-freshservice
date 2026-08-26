# frozen_string_literal: true
class TeamHuddleNotifier < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def send_mail(options)
    set_email_config(options[:email_config])
    headers = {
      to: options[:recipients],
      from: options[:from],
      subject: options[:subject],
      sent_on: Time.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress':  'DR, RN, OOF, AutoReply'
    }

    headers.merge!(make_header('Huddle Notification', Account.current.id, nil, options[:ticket_display_id]))

    mail(headers) do |part|
      part.html { options[:email_body] }
    end
  end
end

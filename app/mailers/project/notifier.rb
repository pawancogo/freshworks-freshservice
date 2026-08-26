# frozen_string_literal: true
class Project::Notifier < ApplicationMailer
  include EmailHelper
  layout 'email_font'

  def send_mail(options)
    set_email_config
    headers = {
      to: options[:recipients],
      from: Account.current.default_friendly_email,
      subject: options[:subject],
      sent_on: Time.now,
      'Auto-Submitted': 'auto-generated',
      'X-Auto-Response-Suppress':  'DR, RN, OOF, AutoReply'
    }

    headers.merge!(make_header('Project Notification', Account.current.id))

    mail(headers) do |part|
      part.html { options[:email_body] }
    end
  end
end

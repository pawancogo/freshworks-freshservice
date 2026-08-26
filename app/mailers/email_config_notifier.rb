class EmailConfigNotifier < ApplicationMailer
  
  layout "email_font", :except => [:activation_instructions]
  include EmailHelper 

  def activation_instructions(email_config, options = {})
    host = email_config.account.host
    protocol = email_config.account.url_protocol
    portal_name = email_config.account.portal_name
    if options[:portal].present? && email_config.account.msp?
      host = options[:portal].host
      protocol = options[:portal].url_protocol
      portal_name = options[:portal].portal_name
    end
    headers = {
      subject: "Verify your mailbox added in Freshservice for #{portal_name}",
      from: AppConfig[:activation_email][Rails.env],
      to: email_config.reply_email,
      sent_on: Time.zone.now,
      "Reply-to" => Account.current.system_user_email,
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Email Config Activation Instructions", email_config.account_id))
    @activation_url = admin_register_email_url(email_config.activator_token, host: host, protocol: protocol)
    @email_config   = email_config
    mail(headers) do |part|
      part.html { render 'mailbox_activation_instructions', formats: [:html] }
    end
  end
  
  def test_email(email_config, subject = "Woohoo.. Your Freshservice Test Mail", body = nil)
    headers = {
      subject: subject,
      from: "#{Freshservice::Support.support_name} Test <#{Helpdesk::EMAIL[:requester_from_address]}>",
      to: email_config.reply_email,
      sent_on: Time.zone.now,
      "Reply-to" => Helpdesk::EMAIL[:requester_from_address],
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header("Freshdesk Test Email", email_config.account_id, SYSTEM))
    @email_config = email_config
    @email_body = body
    mail(headers) do |part|
      part.html { render "test_email" }
    end
  end

  def custom_mailbox_error(options = {})
    @email_mailbox = options[:email_mailbox]
    notification = custom_mailbox_notification_options(options)
    headers = {
      to: options[:to_emails],
      from: Helpdesk::EMAIL[:from],
      subject: notification[:subject],
      cc: options[:cc] || ''
    }
    headers.merge!(make_header("Custom Mailbox Notification", Account.current.id, SYSTEM))
    mail(headers) { |part| part.html { render notification[:template] } }
  end

  private

  def custom_mailbox_notification_options(options)
    if options[:warning_notification]
      @failure_count = options[:failure_count]
      {
        template: 'custom_mailbox_suspension_warning',
        subject: 'Action needed: Outbound email delivery may be suspended due to delivery failures'
      }
    elsif Account.current.custom_mailbox_enhancements? && MailboxConstants::ALL_INTERNAL_ERROR_TYPE_NAMES.include?(options[:error_type_name])
      @error_type_name = options[:error_type_name]
      @is_imap = options[:is_imap]
      {
        template: 'custom_mailbox_imap_and_smtp_error',
        subject: "#{I18n.t("js_translations.mailbox.common.email_subject_title")} - #{I18n.t("js_translations.mailbox.mailbox_errors.#{options[:error_type_name]}.modal_title")}"
      }
    else
      {
        template: 'custom_mailbox_error',
        subject: I18n.t("custom_mailbox_admin_email_notifications.subject")
      }
    end
  end
end
